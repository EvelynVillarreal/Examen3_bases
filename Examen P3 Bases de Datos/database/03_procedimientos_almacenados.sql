-- Procedimientos almacenados para CRUD de Ventas
-- Concesionario de Autos

-- PROCEDIMIENTOS PARA GESTIÓN DE VENTAS

-- 1. PROCEDIMIENTO PARA INSERTAR UNA NUEVA VENTA
CREATE OR REPLACE FUNCTION sp_insertar_venta(
    p_id_cliente INTEGER,
    p_id_auto INTEGER,
    p_id_forma_pago INTEGER,
    p_fecha_venta DATE,
    p_precio_final DECIMAL(10,2),
    p_monto_cuota_inicial DECIMAL(10,2) DEFAULT 0,
    p_cantidad_cuotas INTEGER DEFAULT 1,
    p_interes DECIMAL(5,2) DEFAULT 0,
    p_vendedor VARCHAR(50) DEFAULT NULL,
    p_notas TEXT DEFAULT NULL
)
RETURNS INTEGER AS $$
DECLARE
    v_id_venta INTEGER;
    v_precio_auto DECIMAL(10,2);
    v_stock_actual INTEGER;
    v_error_message TEXT;
BEGIN
    -- Validaciones basicas
    IF p_id_cliente IS NULL THEN
        RAISE EXCEPTION 'El ID del cliente es obligatorio';
    END IF;
    
    IF p_id_auto IS NULL THEN
        RAISE EXCEPTION 'El ID del auto es obligatorio';
    END IF;
    
    IF p_id_forma_pago IS NULL THEN
        RAISE EXCEPTION 'La forma de pago es obligatoria';
    END IF;
    
    IF p_fecha_venta IS NULL THEN
        RAISE EXCEPTION 'La fecha de venta es obligatoria';
    END IF;
    
    IF p_precio_final IS NULL OR p_precio_final <= 0 THEN
        RAISE EXCEPTION 'El precio final debe ser mayor a cero';
    END IF;
    
    -- Verificar que el cliente existe
    IF NOT EXISTS (SELECT 1 FROM clientes WHERE id_cliente = p_id_cliente) THEN
        RAISE EXCEPTION 'El cliente con ID % no existe', p_id_cliente;
    END IF;
    
    -- Verificar que el auto existe
    IF NOT EXISTS (SELECT 1 FROM autos WHERE id_auto = p_id_auto) THEN
        RAISE EXCEPTION 'El auto con ID % no existe', p_id_auto;
    END IF;
    
    -- Verificar que la forma de pago existe
    IF NOT EXISTS (SELECT 1 FROM formas_pago WHERE id_forma_pago = p_id_forma_pago) THEN
        RAISE EXCEPTION 'La forma de pago con ID % no existe', p_id_forma_pago;
    END IF;
    
    -- Obtener precio y stock del auto
    SELECT precio_venta, stock INTO v_precio_auto, v_stock_actual
    FROM autos WHERE id_auto = p_id_auto;
    
    -- Validar que el precio final sea razonable (no menos del 80% del precio del auto)
    IF p_precio_final < v_precio_auto * 0.8 THEN
        RAISE EXCEPTION 'El precio final no puede ser menor al 80%% del precio del auto (%.2f)', v_precio_auto * 0.8;
    END IF;
    
    -- Validar stock disponible
    IF v_stock_actual <= 0 THEN
        RAISE EXCEPTION 'No hay stock disponible para este auto';
    END IF;
    
    -- Validar cuotas e intereses
    IF p_cantidad_cuotas < 1 THEN
        RAISE EXCEPTION 'La cantidad de cuotas debe ser mayor a cero';
    END IF;
    
    IF p_interes < 0 OR p_interes > 100 THEN
        RAISE EXCEPTION 'El interes debe estar entre 0 y 100';
    END IF;
    
    -- Validar que el monto de cuota inicial no exceda el precio final
    IF p_monto_cuota_inicial > p_precio_final THEN
        RAISE EXCEPTION 'El monto de cuota inicial no puede exceder el precio final';
    END IF;
    
    -- Iniciar transaccion
    BEGIN
        -- Insertar la venta
        INSERT INTO ventas (
            id_cliente, 
            id_auto, 
            id_forma_pago, 
            fecha_venta, 
            precio_final,
            monto_cuota_inicial,
            cantidad_cuotas,
            interes,
            vendedor,
            notas,
            estado
        ) VALUES (
            p_id_cliente,
            p_id_auto,
            p_id_forma_pago,
            p_fecha_venta,
            p_precio_final,
            p_monto_cuota_inicial,
            p_cantidad_cuotas,
            p_interes,
            p_vendedor,
            p_notas,
            'Completada'
        )
        RETURNING id_venta INTO v_id_venta;
        
        -- Actualizar stock del auto
        UPDATE autos 
        SET stock = stock - 1,
            disponible = CASE WHEN stock - 1 <= 0 THEN false ELSE disponible END
        WHERE id_auto = p_id_auto;
        
        -- Confirmar transaccion
        RETURN v_id_venta;
        
    EXCEPTION
        WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_error_message = MESSAGE_TEXT;
            RAISE EXCEPTION 'Error al insertar la venta: %', v_error_message;
    END;
    
END;
$$ LANGUAGE plpgsql;

-- 2. PROCEDIMIENTO PARA ACTUALIZAR UNA VENTA
CREATE OR REPLACE FUNCTION sp_actualizar_venta(
    p_id_venta INTEGER,
    p_id_cliente INTEGER DEFAULT NULL,
    p_id_auto INTEGER DEFAULT NULL,
    p_id_forma_pago INTEGER DEFAULT NULL,
    p_fecha_venta DATE DEFAULT NULL,
    p_precio_final DECIMAL(10,2) DEFAULT NULL,
    p_monto_cuota_inicial DECIMAL(10,2) DEFAULT NULL,
    p_cantidad_cuotas INTEGER DEFAULT NULL,
    p_interes DECIMAL(5,2) DEFAULT NULL,
    p_vendedor VARCHAR(50) DEFAULT NULL,
    p_notas TEXT DEFAULT NULL,
    p_estado VARCHAR(20) DEFAULT NULL
)
RETURNS BOOLEAN AS $$
DECLARE
    v_venta_existente RECORD;
    v_error_message TEXT;
BEGIN
    -- Verificar que la venta existe
    SELECT * INTO v_venta_existente FROM ventas WHERE id_venta = p_id_venta;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La venta con ID % no existe', p_id_venta;
    END IF;
    
    -- Si se cambia el auto, validar stock
    IF p_id_auto IS NOT NULL AND p_id_auto != v_venta_existente.id_auto THEN
        IF NOT EXISTS (SELECT 1 FROM autos WHERE id_auto = p_id_auto AND disponible = true AND stock > 0) THEN
            RAISE EXCEPTION 'El nuevo auto no esta disponible o no tiene stock';
        END IF;
    END IF;
    
    -- Validaciones adicionales
    IF p_precio_final IS NOT NULL AND p_precio_final <= 0 THEN
        RAISE EXCEPTION 'El precio final debe ser mayor a cero';
    END IF;
    
    IF p_cantidad_cuotas IS NOT NULL AND p_cantidad_cuotas < 1 THEN
        RAISE EXCEPTION 'La cantidad de cuotas debe ser mayor a cero';
    END IF;
    
    IF p_interes IS NOT NULL AND (p_interes < 0 OR p_interes > 100) THEN
        RAISE EXCEPTION 'El interes debe estar entre 0 y 100';
    END IF;
    
    -- Actualizar venta
    UPDATE ventas SET
        id_cliente = COALESCE(p_id_cliente, id_cliente),
        id_auto = COALESCE(p_id_auto, id_auto),
        id_forma_pago = COALESCE(p_id_forma_pago, id_forma_pago),
        fecha_venta = COALESCE(p_fecha_venta, fecha_venta),
        precio_final = COALESCE(p_precio_final, precio_final),
        monto_cuota_inicial = COALESCE(p_monto_cuota_inicial, monto_cuota_inicial),
        cantidad_cuotas = COALESCE(p_cantidad_cuotas, cantidad_cuotas),
        interes = COALESCE(p_interes, interes),
        vendedor = COALESCE(p_vendedor, vendedor),
        notas = COALESCE(p_notas, notas),
        estado = COALESCE(p_estado, estado)
    WHERE id_venta = p_id_venta;
    
    -- Manejar cambio de auto (actualizar stocks)
    IF p_id_auto IS NOT NULL AND p_id_auto != v_venta_existente.id_auto THEN
        -- Devolver stock al auto anterior
        UPDATE autos 
        SET stock = stock + 1,
            disponible = true
        WHERE id_auto = v_venta_existente.id_auto;
        
        -- Reducir stock del nuevo auto
        UPDATE autos 
        SET stock = stock - 1,
            disponible = CASE WHEN stock - 1 <= 0 THEN false ELSE disponible END
        WHERE id_auto = p_id_auto;
    END IF;
    
    RETURN true;
    
EXCEPTION
    WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_error_message = MESSAGE_TEXT;
        RAISE EXCEPTION 'Error al actualizar la venta: %', v_error_message;
END;
$$ LANGUAGE plpgsql;

-- 3. PROCEDIMIENTO PARA ELIMINAR UNA VENTA
CREATE OR REPLACE FUNCTION sp_eliminar_venta(
    p_id_venta INTEGER,
    p_forzar BOOLEAN DEFAULT false
)
RETURNS BOOLEAN AS $$
DECLARE
    v_venta_existente RECORD;
    v_error_message TEXT;
BEGIN
    -- Verificar que la venta existe
    SELECT * INTO v_venta_existente FROM ventas WHERE id_venta = p_id_venta;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La venta con ID % no existe', p_id_venta;
    END IF;
    
    -- Validar que la venta no este completada (a menos que se fuerce la eliminacion)
    IF v_venta_existente.estado = 'Completada' AND NOT p_forzar THEN
        RAISE EXCEPTION 'No se puede eliminar una venta completada. Use p_forzar = true para forzar la eliminacion';
    END IF;
    
    -- Iniciar transaccion
    BEGIN
        -- Devolver stock del auto si la venta estaba completada
        IF v_venta_existente.estado = 'Completada' THEN
            UPDATE autos 
            SET stock = stock + 1,
                disponible = true
            WHERE id_auto = v_venta_existente.id_auto;
        END IF;
        
        -- Eliminar la venta
        DELETE FROM ventas WHERE id_venta = p_id_venta;
        
        RETURN true;
        
    EXCEPTION
        WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_error_message = MESSAGE_TEXT;
            RAISE EXCEPTION 'Error al eliminar la venta: %', v_error_message;
    END;
    
END;
$$ LANGUAGE plpgsql;

-- 4. PROCEDIMIENTO PARA CONSULTAR VENTAS
CREATE OR REPLACE FUNCTION sp_consultar_ventas(
    p_id_venta INTEGER DEFAULT NULL,
    p_id_cliente INTEGER DEFAULT NULL,
    p_id_auto INTEGER DEFAULT NULL,
    p_fecha_desde DATE DEFAULT NULL,
    p_fecha_hasta DATE DEFAULT NULL,
    p_estado VARCHAR(20) DEFAULT NULL,
    p_limite INTEGER DEFAULT 100,
    p_desplazamiento INTEGER DEFAULT 0
)
RETURNS TABLE (
    id_venta INTEGER,
    nombre_completo_cliente VARCHAR,
    dni_cliente VARCHAR,
    marca_auto VARCHAR,
    modelo_auto VARCHAR,
    anio_modelo INTEGER,
    vin_auto VARCHAR,
    fecha_venta DATE,
    precio_final DECIMAL(10,2),
    forma_pago VARCHAR,
    vendedor VARCHAR,
    estado VARCHAR,
    fecha_registro TIMESTAMP
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        v.id_venta,
        c.nombre || ' ' || c.apellido AS nombre_completo_cliente,
        c.dni AS dni_cliente,
        ma.nombre AS marca_auto,
        mo.nombre AS modelo_auto,
        mo.anio AS anio_modelo,
        a.vin AS vin_auto,
        v.fecha_venta,
        v.precio_final,
        fp.nombre AS forma_pago,
        v.vendedor,
        v.estado,
        v.fecha_registro
    FROM ventas v
    LEFT JOIN clientes c ON v.id_cliente = c.id_cliente
    LEFT JOIN autos a ON v.id_auto = a.id_auto
    LEFT JOIN modelos mo ON a.id_modelo = mo.id_modelo
    LEFT JOIN marcas ma ON mo.id_marca = ma.id_marca
    LEFT JOIN formas_pago fp ON v.id_forma_pago = fp.id_forma_pago
    WHERE 
        (p_id_venta IS NULL OR v.id_venta = p_id_venta) AND
        (p_id_cliente IS NULL OR v.id_cliente = p_id_cliente) AND
        (p_id_auto IS NULL OR v.id_auto = p_id_auto) AND
        (p_fecha_desde IS NULL OR v.fecha_venta >= p_fecha_desde) AND
        (p_fecha_hasta IS NULL OR v.fecha_venta <= p_fecha_hasta) AND
        (p_estado IS NULL OR v.estado = p_estado)
    ORDER BY v.fecha_venta DESC, v.id_venta DESC
    LIMIT p_limite OFFSET p_desplazamiento;
END;
$$ LANGUAGE plpgsql;

-- 5. PROCEDIMIENTO PARA OBTENER UNA VENTA ESPECIFICA
CREATE OR REPLACE FUNCTION sp_obtener_venta(p_id_venta INTEGER)
RETURNS RECORD AS $$
DECLARE
    v_venta RECORD;
BEGIN
    SELECT 
        v.*,
        c.nombre || ' ' || c.apellido AS nombre_completo_cliente,
        c.dni AS dni_cliente,
        ma.nombre || ' ' || mo.nombre AS descripcion_auto,
        a.vin AS vin_auto,
        a.color AS color_auto,
        fp.nombre AS nombre_forma_pago
    INTO v_venta
    FROM ventas v
    LEFT JOIN clientes c ON v.id_cliente = c.id_cliente
    LEFT JOIN autos a ON v.id_auto = a.id_auto
    LEFT JOIN modelos mo ON a.id_modelo = mo.id_modelo
    LEFT JOIN marcas ma ON mo.id_marca = ma.id_marca
    LEFT JOIN formas_pago fp ON v.id_forma_pago = fp.id_forma_pago
    WHERE v.id_venta = p_id_venta;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Venta con ID % no encontrada', p_id_venta;
    END IF;
    
    RETURN v_venta;
END;
$$ LANGUAGE plpgsql;

-- 6. PROCEDIMIENTO PARA ESTADISTICAS DE VENTAS
CREATE OR REPLACE FUNCTION sp_estadisticas_ventas(
    p_fecha_desde DATE DEFAULT NULL,
    p_fecha_hasta DATE DEFAULT NULL
)
RETURNS TABLE (
    total_ventas BIGINT,
    total_ingresos DECIMAL(15,2),
    promedio_venta DECIMAL(10,2),
    venta_maxima DECIMAL(10,2),
    venta_minima DECIMAL(10,2),
    ventas_completadas BIGINT,
    ventas_pendientes BIGINT,
    ventas_canceladas BIGINT
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        COUNT(*) AS total_ventas,
        COALESCE(SUM(precio_final), 0) AS total_ingresos,
        COALESCE(AVG(precio_final), 0) AS promedio_venta,
        COALESCE(MAX(precio_final), 0) AS venta_maxima,
        COALESCE(MIN(precio_final), 0) AS venta_minima,
        COUNT(CASE WHEN estado = 'Completada' THEN 1 END) AS ventas_completadas,
        COUNT(CASE WHEN estado = 'Pendiente' THEN 1 END) AS ventas_pendientes,
        COUNT(CASE WHEN estado = 'Cancelada' THEN 1 END) AS ventas_canceladas
    FROM ventas
    WHERE 
        (p_fecha_desde IS NULL OR fecha_venta >= p_fecha_desde) AND
        (p_fecha_hasta IS NULL OR fecha_venta <= p_fecha_hasta);
END;
$$ LANGUAGE plpgsql;

COMMIT;