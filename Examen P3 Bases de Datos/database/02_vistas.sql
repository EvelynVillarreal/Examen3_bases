-- Vista para mostrar informacion completa de ventas
-- Incluye: nombre completo del cliente, marca y modelo del auto, fecha de venta, total de venta, forma de pago

DROP VIEW IF EXISTS vista_ventas_completas;

CREATE VIEW vista_ventas_completas AS
SELECT 
    v.id_venta,
    -- Nombre completo del cliente
    c.nombre || ' ' || c.apellido AS nombre_completo_cliente,
    c.dni AS dni_cliente,
    c.telefono AS telefono_cliente,
    c.email AS email_cliente,
    
    -- Marca y modelo del auto
    ma.nombre AS marca_auto,
    mo.nombre AS modelo_auto,
    mo.anio AS anio_modelo,
    a.vin AS vin_auto,
    a.color AS color_auto,
    
    -- Informacion de la venta
    v.fecha_venta,
    v.precio_final AS total_venta,
    v.monto_cuota_inicial,
    v.cantidad_cuotas,
    v.interes,
    v.estado,
    v.vendedor,
    v.notas,
    
    -- Forma de pago
    fp.nombre AS forma_pago,
    fp.descripcion AS descripcion_pago,
    
    -- Información adicional
    v.fecha_registro AS fecha_registro_venta,
    CASE 
        WHEN v.estado = 'Completada' THEN 'Completada'
        WHEN v.estado = 'Pendiente' THEN 'Pendiente'
        WHEN v.estado = 'Cancelada' THEN 'Cancelada'
        ELSE v.estado
    END AS estado_formateado,
    
    -- Calcular valor de cuota mensual (si aplica)
    CASE 
        WHEN v.cantidad_cuotas > 1 AND v.interes > 0 THEN
            ROUND((v.precio_final - v.monto_cuota_inicial) * (1 + v.interes/100) / v.cantidad_cuotas, 2)
        WHEN v.cantidad_cuotas > 1 THEN
            ROUND((v.precio_final - v.monto_cuota_inicial) / v.cantidad_cuotas, 2)
        ELSE 0
    END AS valor_cuota_mensual

FROM ventas v
LEFT JOIN clientes c ON v.id_cliente = c.id_cliente
LEFT JOIN autos a ON v.id_auto = a.id_auto
LEFT JOIN modelos mo ON a.id_modelo = mo.id_modelo
LEFT JOIN marcas ma ON mo.id_marca = ma.id_marca
LEFT JOIN formas_pago fp ON v.id_forma_pago = fp.id_forma_pago
ORDER BY v.fecha_venta DESC, v.id_venta DESC;

-- Vista simplificada para el formulario web (solo campos solicitados)
CREATE VIEW vista_ventas_web AS
SELECT 
    v.id_venta,
    c.nombre || ' ' || c.apellido AS nombre_completo_cliente,
    ma.nombre || ' ' || mo.nombre AS marca_modelo_auto,
    v.fecha_venta,
    v.precio_final AS total_venta,
    fp.nombre AS forma_pago
FROM ventas v
LEFT JOIN clientes c ON v.id_cliente = c.id_cliente
LEFT JOIN autos a ON v.id_auto = a.id_auto
LEFT JOIN modelos mo ON a.id_modelo = mo.id_modelo
LEFT JOIN marcas ma ON mo.id_marca = ma.id_marca
LEFT JOIN formas_pago fp ON v.id_forma_pago = fp.id_forma_pago
ORDER BY v.fecha_venta DESC, v.id_venta DESC;

-- Vista para autocomplete en formularios
CREATE VIEW vista_clientes_autocomplete AS
SELECT 
    id_cliente,
    nombre || ' ' || apellido AS nombre_completo,
    dni,
    email
FROM clientes
ORDER BY apellido, nombre;

CREATE VIEW vista_autos_disponibles AS
SELECT 
    a.id_auto,
    ma.nombre || ' ' || mo.nombre || ' (' || mo.anio || ')' AS descripcion_auto,
    a.vin,
    a.precio_venta,
    a.color,
    a.stock
FROM autos a
LEFT JOIN modelos mo ON a.id_modelo = mo.id_modelo
LEFT JOIN marcas ma ON mo.id_marca = ma.id_marca
WHERE a.disponible = true AND a.stock > 0
ORDER BY ma.nombre, mo.nombre;

-- Vista para estadisticas de ventas
CREATE VIEW vista_estadisticas_ventas AS
SELECT 
    COUNT(*) AS total_ventas,
    SUM(precio_final) AS total_ingresos,
    AVG(precio_final) AS promedio_venta,
    MAX(precio_final) AS venta_maxima,
    MIN(precio_final) AS venta_minima,
    COUNT(CASE WHEN estado = 'Completada' THEN 1 END) AS ventas_completadas,
    COUNT(CASE WHEN estado = 'Pendiente' THEN 1 END) AS ventas_pendientes,
    COUNT(CASE WHEN estado = 'Cancelada' THEN 1 END) AS ventas_canceladas
FROM ventas;

-- Vista de ventas por mes
CREATE VIEW vista_ventas_mensuales AS
SELECT 
    DATE_TRUNC('month', fecha_venta) AS mes,
    COUNT(*) AS total_ventas,
    SUM(precio_final) AS total_ingresos,
    AVG(precio_final) AS promedio_venta
FROM ventas
WHERE fecha_venta >= DATE_TRUNC('year', CURRENT_DATE) - INTERVAL '1 year'
GROUP BY DATE_TRUNC('month', fecha_venta)
ORDER BY mes DESC;

COMMIT;