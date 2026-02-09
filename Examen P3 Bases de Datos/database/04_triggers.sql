-- Funcion para validar formato de email
CREATE OR REPLACE FUNCTION validar_email()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.email IS NOT NULL AND NEW.email != '' THEN
        IF NEW.email !~ '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' THEN
            RAISE EXCEPTION 'El formato del email % no es valido', NEW.email;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Funcion para validar precios positivos
CREATE OR REPLACE FUNCTION validar_precio_positivo()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.precio_base <= 0 THEN
        RAISE EXCEPTION 'El precio base debe ser mayor a cero';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Funcion para validar precio de venta
CREATE OR REPLACE FUNCTION validar_precio_venta()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.precio_venta <= 0 THEN
        RAISE EXCEPTION 'El precio de venta debe ser mayor a cero';
    END IF;
    
    -- Si se esta actualizando, verificar que no sea inferior al 80% del precio base
    IF TG_OP = 'UPDATE' THEN
        DECLARE
            v_precio_base DECIMAL(10,2);
        BEGIN
            SELECT precio_base INTO v_precio_base 
            FROM modelos 
            WHERE id_modelo = NEW.id_modelo;
            
            IF NEW.precio_venta < v_precio_base * 0.8 THEN
                RAISE EXCEPTION 'El precio de venta no puede ser inferior al 80%% del precio base (%.2f)', v_precio_base * 0.8;
            END IF;
        END;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Funcion para validar stock no negativo
CREATE OR REPLACE FUNCTION validar_stock()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.stock < 0 THEN
        RAISE EXCEPTION 'El stock no puede ser negativo';
    END IF;
    
    -- Actualizar disponibilidad automaticamente
    NEW.disponible := (NEW.stock > 0);
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Funcion para validar VIN (Vehicle Identification Number)
CREATE OR REPLACE FUNCTION validar_vin()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.vin IS NOT NULL THEN
        -- Validar longitud basica (17 caracteres estándar)
        IF LENGTH(NEW.vin) != 17 THEN
            RAISE EXCEPTION 'El VIN debe tener exactamente 17 caracteres';
        END IF;
        
        -- Validar que no contenga caracteres especiales (excepto I, O, Q que no se usan)
        IF NEW.vin ~ '[IOQ]' THEN
            RAISE EXCEPTION 'El VIN no puede contener las letras I, O, o Q';
        END IF;
        
        -- Validar formato alfanumerico
        IF NEW.vin !~ '^[A-HJ-NPR-Z0-9]{17}$' THEN
            RAISE EXCEPTION 'El formato del VIN no es valido. Debe ser alfanumerico de 17 caracteres';
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Funcion para validar fecha de venta no futura
CREATE OR REPLACE FUNCTION validar_fecha_venta()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.fecha_venta > CURRENT_DATE THEN
        RAISE EXCEPTION 'La fecha de venta no puede ser futura';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Funcion para validar cantidad de cuotas y relacion con precio
CREATE OR REPLACE FUNCTION validar_terminos_venta()
RETURNS TRIGGER AS $$
BEGIN
    -- Validar cantidad de cuotas
    IF NEW.cantidad_cuotas IS NULL OR NEW.cantidad_cuotas < 1 THEN
        RAISE EXCEPTION 'La cantidad de cuotas debe ser mayor a cero';
    END IF;
    
    -- Validar interes
    IF NEW.interes IS NULL OR NEW.interes < 0 OR NEW.interes > 100 THEN
        RAISE EXCEPTION 'El interes debe estar entre 0 y 100';
    END IF;
    
    -- Validar cuota inicial
    IF NEW.monto_cuota_inicial IS NULL THEN
        NEW.monto_cuota_inicial := 0;
    END IF;
    
    IF NEW.monto_cuota_inicial < 0 THEN
        RAISE EXCEPTION 'El monto de cuota inicial no puede ser negativo';
    END IF;
    
    -- Validar que la cuota inicial no exceda el precio final
    IF NEW.monto_cuota_inicial > NEW.precio_final THEN
        RAISE EXCEPTION 'El monto de cuota inicial no puede exceder el precio final';
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Funcion para auditar cambios importantes
CREATE OR REPLACE FUNCTION auditar_cambios_ventas()
RETURNS TRIGGER AS $$
BEGIN
    -- Si se cambia el estado a 'Completada', registrar timestamp especifico
    IF TG_OP = 'UPDATE' AND 
       OLD.estado != 'Completada' AND 
       NEW.estado = 'Completada' THEN
        NEW.fecha_registro := CURRENT_TIMESTAMP;
    END IF;
    
    -- Validar que no se puedan modificar ventas muy antiguas (más de 1 año) sin autorizacion
    IF TG_OP = 'UPDATE' AND 
       EXTRACT(YEAR FROM AGE(CURRENT_DATE, OLD.fecha_venta)) > 1 THEN
        RAISE NOTICE 'Advertencia: Se esta modificando una venta con mas de 1 anio de antigüedad';
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- CREACION DE TRIGGERS

-- Trigger para validar email y DNI de clientes
CREATE TRIGGER trg_validar_cliente
    BEFORE INSERT OR UPDATE ON clientes
    FOR EACH ROW EXECUTE FUNCTION validar_email();

-- Trigger para validar precios y datos de modelos
CREATE TRIGGER trg_validar_precio_modelo
    BEFORE INSERT OR UPDATE ON modelos
    FOR EACH ROW EXECUTE FUNCTION validar_precio_positivo();

-- Trigger para validar autos (VIN, precio, stock)
CREATE TRIGGER trg_validar_vin_auto
    BEFORE INSERT OR UPDATE ON autos
    FOR EACH ROW EXECUTE FUNCTION validar_vin();

CREATE TRIGGER trg_validar_precio_venta_auto
    BEFORE INSERT OR UPDATE ON autos
    FOR EACH ROW EXECUTE FUNCTION validar_precio_venta();

CREATE TRIGGER trg_validar_stock_auto
    BEFORE INSERT OR UPDATE ON autos
    FOR EACH ROW EXECUTE FUNCTION validar_stock();

-- Trigger para validar datos de ventas
CREATE TRIGGER trg_validar_fecha_venta
    BEFORE INSERT OR UPDATE ON ventas
    FOR EACH ROW EXECUTE FUNCTION validar_fecha_venta();

CREATE TRIGGER trg_validar_terminos_venta
    BEFORE INSERT OR UPDATE ON ventas
    FOR EACH ROW EXECUTE FUNCTION validar_terminos_venta();

CREATE TRIGGER trg_auditar_cambios_ventas
    BEFORE UPDATE ON ventas
    FOR EACH ROW EXECUTE FUNCTION auditar_cambios_ventas();


-- Funcion para control automático de inventario
CREATE OR REPLACE FUNCTION control_inventario_venta()
RETURNS TRIGGER AS $$
DECLARE
    v_stock_actual INTEGER;
    v_auto_disponible BOOLEAN;
BEGIN
    IF TG_OP = 'INSERT' THEN
        -- Para nuevas ventas, verificar stock y actualizar automaticamente
        SELECT stock INTO v_stock_actual 
        FROM autos 
        WHERE id_auto = NEW.id_auto;
        
        IF v_stock_actual <= 0 THEN
            RAISE EXCEPTION 'No hay stock disponible para este auto';
        END IF;
        
        -- Actualizar stock
        UPDATE autos 
        SET stock = stock - 1,
            disponible = CASE WHEN stock - 1 <= 0 THEN false ELSE disponible END
        WHERE id_auto = NEW.id_auto;
        
        ELSIF TG_OP = 'UPDATE' THEN
        -- Si se cambia el auto, gestionar cambio de stock
        IF OLD.id_auto != NEW.id_auto THEN
            -- Devolver stock al auto anterior
            UPDATE autos 
            SET stock = stock + 1,
                disponible = true
            WHERE id_auto = OLD.id_auto;
            
            -- Verificar stock del nuevo auto
            SELECT stock INTO v_stock_actual 
            FROM autos 
            WHERE id_auto = NEW.id_auto;
            
            IF v_stock_actual <= 0 THEN
                RAISE EXCEPTION 'No hay stock disponible para el nuevo auto';
            END IF;
            
            -- Reducir stock del nuevo auto
            UPDATE autos 
            SET stock = stock - 1,
                disponible = CASE WHEN stock - 1 <= 0 THEN false ELSE disponible END
            WHERE id_auto = NEW.id_auto;
        END IF;
        
        ELSIF TG_OP = 'DELETE' THEN
        -- Al eliminar, devolver stock al inventario
        UPDATE autos 
        SET stock = stock + 1,
            disponible = true
        WHERE id_auto = OLD.id_auto;
    END IF;
    
    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

-- Trigger para control automatico de inventario
CREATE TRIGGER trg_control_inventario_venta
    AFTER INSERT OR UPDATE OR DELETE ON ventas
    FOR EACH ROW EXECUTE FUNCTION control_inventario_venta();

COMMIT;