-- Base de datos para Concesionario de Autos
-- Creado: 2026-02-09

-- Eliminar base de datos si existe
DROP DATABASE IF EXISTS concesionario_autos;

-- Crear base de datos
CREATE DATABASE concesionario_autos
    WITH 
    OWNER = postgres
    ENCODING = 'UTF8'
    CONNECTION LIMIT = -1;


-- Tabla de clientes
CREATE TABLE clientes (
    id_cliente SERIAL PRIMARY KEY,
    nombre VARCHAR(50) NOT NULL,
    apellido VARCHAR(50) NOT NULL,
    dni VARCHAR(15) UNIQUE NOT NULL,
    telefono VARCHAR(20),
    email VARCHAR(100),
    direccion TEXT,
    fecha_registro TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Tabla de marcas
CREATE TABLE marcas (
    id_marca SERIAL PRIMARY KEY,
    nombre VARCHAR(50) UNIQUE NOT NULL,
    pais_origen VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Tabla de modelos
CREATE TABLE modelos (
    id_modelo SERIAL PRIMARY KEY,
    id_marca INTEGER REFERENCES marcas(id_marca) ON DELETE CASCADE,
    nombre VARCHAR(50) NOT NULL,
    anio INTEGER NOT NULL,
    precio_base DECIMAL(10,2) NOT NULL,
    tipo_combustible VARCHAR(20) CHECK (tipo_combustible IN ('Gasolina', 'Diésel', 'Eléctrico', 'Híbrido')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(id_marca, nombre, anio)
);
ALTER TABLE modelos
DROP CONSTRAINT IF EXISTS modelos_tipo_combustible_check;  -- Reemplaza por el nombre real
ALTER TABLE modelos
ADD CONSTRAINT ck_modelos_tipo_combustible
CHECK (tipo_combustible IN ('Gasolina', 'Diesel', 'Electrico', 'Hibrido'));


-- Tabla de autos (inventario)
CREATE TABLE autos (
    id_auto SERIAL PRIMARY KEY,
    id_modelo INTEGER REFERENCES modelos(id_modelo) ON DELETE RESTRICT,
    vin VARCHAR(17) UNIQUE NOT NULL,
    color VARCHAR(30),
    motor VARCHAR(50),
    precio_venta DECIMAL(10,2) NOT NULL,
    stock INTEGER DEFAULT 1,
    disponible BOOLEAN DEFAULT true,
    fecha_ingreso TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT precio_positivo CHECK (precio_venta > 0),
    CONSTRAINT stock_positivo CHECK (stock >= 0)
);

-- Tabla de formas de pago
CREATE TABLE formas_pago (
    id_forma_pago SERIAL PRIMARY KEY,
    nombre VARCHAR(30) UNIQUE NOT NULL,
    descripcion TEXT,
    activo BOOLEAN DEFAULT true
);

-- Tabla de ventas
CREATE TABLE ventas (
    id_venta SERIAL PRIMARY KEY,
    id_cliente INTEGER REFERENCES clientes(id_cliente) ON DELETE RESTRICT,
    id_auto INTEGER REFERENCES autos(id_auto) ON DELETE RESTRICT,
    id_forma_pago INTEGER REFERENCES formas_pago(id_forma_pago) ON DELETE RESTRICT,
    fecha_venta DATE NOT NULL,
    precio_final DECIMAL(10,2) NOT NULL,
    monto_cuota_inicial DECIMAL(10,2) DEFAULT 0,
    cantidad_cuotas INTEGER DEFAULT 1,
    interes DECIMAL(5,2) DEFAULT 0,
    estado VARCHAR(20) DEFAULT 'Completada' CHECK (estado IN ('Pendiente', 'Completada', 'Cancelada')),
    vendedor VARCHAR(50),
    notas TEXT,
    fecha_registro TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT precio_final_positivo CHECK (precio_final > 0),
    CONSTRAINT cuotas_positivas CHECK (cantidad_cuotas > 0),
    CONSTRAINT interes_valido CHECK (interes >= 0 AND interes <= 100)
);

-- Insertar datos iniciales

-- Marcas
INSERT INTO marcas (nombre, pais_origen) VALUES
('Toyota', 'Japon'),
('Honda', 'Japon'),
('Ford', 'Estados Unidos'),
('Chevrolet', 'Estados Unidos'),
('Volkswagen', 'Alemania'),
('BMW', 'Alemania'),
('Mercedes-Benz', 'Alemania'),
('Nissan', 'Japon'),
('Hyundai', 'Corea del Sur'),
('Kia', 'Corea del Sur');

-- Modelos
INSERT INTO modelos (id_marca, nombre, anio, precio_base, tipo_combustible) VALUES
(1, 'Corolla', 2023, 22000.00, 'Gasolina'),
(1, 'Hilux', 2023, 35000.00, 'Diesel'),
(1, 'Yaris', 2023, 18000.00, 'Gasolina'),
(2, 'Civic', 2023, 24000.00, 'Gasolina'),
(2, 'CR-V', 2023, 32000.00, 'Gasolina'),
(2, 'Accord', 2023, 28000.00, 'Gasolina'),
(3, 'Mustang', 2023, 45000.00, 'Gasolina'),
(3, 'F-150', 2023, 40000.00, 'Gasolina'),
(3, 'Explorer', 2023, 38000.00, 'Gasolina'),
(4, 'Camaro', 2023, 42000.00, 'Gasolina'),
(4, 'Silverado', 2023, 41000.00, 'Gasolina'),
(4, 'Equinox', 2023, 26000.00, 'Gasolina'),
(5, 'Golf', 2023, 23000.00, 'Gasolina'),
(5, 'Passat', 2023, 29000.00, 'Gasolina'),
(5, 'Tiguan', 2023, 31000.00, 'Gasolina'),
(6, 'Serie 3', 2023, 48000.00, 'Gasolina'),
(6, 'X5', 2023, 65000.00, 'Gasolina'),
(6, 'Serie 5', 2023, 58000.00, 'Gasolina'),
(7, 'Clase C', 2023, 52000.00, 'Gasolina'),
(7, 'GLE', 2023, 70000.00, 'Gasolina'),
(7, 'Clase E', 2023, 62000.00, 'Gasolina');

-- Formas de pago
INSERT INTO formas_pago (nombre, descripcion) VALUES
('Contado', 'Pago completo al contado'),
('Credito', 'Financiamiento a plazos'),
('Tarjeta de Credito', 'Pago con tarjeta de credito'),
('Transferencia Bancaria', 'Transferencia electronica');

-- Clientes de ejemplo
INSERT INTO clientes (nombre, apellido, dni, telefono, email, direccion) VALUES
('Juan', 'Perez', '12345678A', '600123456', 'juan.perez@email.com', 'Av. Mariana de Jesus E6-136 y Av. Amazonas, Quito'),
('María', 'Garcia', '87654321B', '600654321', 'maria.garcia@email.com', 'Robles E3-33 y Ulpiano Paez, Quito'),
('Carlos', 'Lopez', '11223344C', '600111222', 'carlos.lopez@email.com', 'Av. Abdon Calderon, Sangolqui'),
('Ana', 'Martinez', '55667788D', '600333444', 'ana.martinez@email.com', '12 de Octubre y Veintimilla, Quito'),
('Luis', 'Sanchez', '99887766E', '600555666', 'luis.sanchez@email.com', 'Calle Quito y 10 de Agosto, Quito');
select*from formas_pago
-- Autos disponibles
INSERT INTO autos (id_modelo, vin, color, motor, precio_venta, stock) VALUES
(3, '1HGBH41JXMN109186', 'Blanco', '2.0L 4 cilindros', 24000.00, 5),
(3, '1HGBH41JXMN109187', 'Negro', '2.0L 4 cilindros', 24000.00, 3),
(4, '2FTYR12C3PCA12345', 'Rojo', '2.8L Turbo Diesel', 38000.00, 2),
(5, '3JCBR1C2HEF678901', 'Azul', '1.5L 4 cilindros', 19000.00, 4),
(6, '4HGCM82633A004352', 'Plateado', '1.5L Turbo', 26000.00, 3),
(7, '5YJ3E1EA4JF000001', 'Gris', '1.5L Turbo', 34000.00, 2),
(8, '6HGCN2A15BA098765', 'Blanco', '2.0L 4 cilindros', 30000.00, 3),
(9, '1FA6P8CF3D5400001', 'Rojo', '5.0L V8', 48000.00, 1),
(10, '1FTFW1ET5DFC12345', 'Azul', '3.3L V6', 42000.00, 2),
(11, '1FM5K8GC4EGA23456', 'Negro', '2.3L EcoBoost', 40000.00, 3);

-- Ventas de ejemplo
INSERT INTO ventas (id_cliente, id_auto, id_forma_pago, fecha_venta, precio_final, vendedor) VALUES
(1, 11, 1, '2026-01-15', 24000.00, 'Pedro Gomez'),
(2, 13, 2, '2026-01-20', 38000.00, 'Maria Rodriguez'),
(3, 16, 3, '2026-01-22', 34000.00, 'Juan Carlos Lopez'),
(4, 17, 1, '2026-01-30', 30000.00, 'Ana Maria Silva'),
(5, 20, 4, '2026-02-8', 40000.00, 'Luis Fernando Perez');

-- Indices para optimizar consultas
CREATE INDEX idx_clientes_dni ON clientes(dni);
CREATE INDEX idx_autos_vin ON autos(vin);
CREATE INDEX idx_ventas_fecha ON ventas(fecha_venta);
CREATE INDEX idx_ventas_cliente ON ventas(id_cliente);
CREATE INDEX idx_ventas_auto ON ventas(id_auto);
CREATE INDEX idx_modelos_marca ON modelos(id_marca);

COMMIT;