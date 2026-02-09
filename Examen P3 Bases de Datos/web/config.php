<?php
/**
 * Configuración de la base de datos PostgreSQL
 * Concesionario de Autos
 */

// Configuración de conexión
define('DB_HOST', 'localhost');
define('DB_PORT', '5432');
define('DB_NAME', 'concesionario_autos');
define('DB_USER', 'postgres');
define('DB_PASSWORD', '899105'); // Cambiar por la contraseña correcta

// Configuración de la aplicación
define('APP_NAME', 'Concesionario de Autos');
define('APP_VERSION', '1.0.0');

// Configuración de zona horaria
date_default_timezone_set('America/Mexico_City');

// Configuración de error reporting
error_reporting(E_ALL);
ini_set('display_errors', 1);

// Función para conectar a la base de datos
function conectarDB() {
    try {
        $dsn = "pgsql:host=" . DB_HOST . ";port=" . DB_PORT . ";dbname=" . DB_NAME . ";";
        $options = [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES => false,
        ];
        
        $pdo = new PDO($dsn, DB_USER, DB_PASSWORD, $options);
        return $pdo;
    } catch (PDOException $e) {
        error_log("Error de conexión a la base de datos: " . $e->getMessage());
        throw new Exception("Error al conectar con la base de datos. Por favor, contacte al administrador.");
    }
}

// Función para ejecutar procedimientos almacenados
function ejecutarProcedimiento($nombreProcedimiento, $parametros = []) {
    try {
        $pdo = conectarDB();
        
        // Construir la llamada al procedimiento
        $sql = "SELECT * FROM " . $nombreProcedimiento . "(";
        
        if (!empty($parametros)) {
            $placeholders = [];
            foreach ($parametros as $param) {
                if (is_null($param)) {
                    $placeholders[] = 'NULL';
                } elseif (is_string($param)) {
                    $placeholders[] = "'" . pg_escape_string($param) . "'";
                } elseif (is_bool($param)) {
                    $placeholders[] = $param ? 'true' : 'false';
                } else {
                    $placeholders[] = $param;
                }
            }
            $sql .= implode(', ', $placeholders);
        }
        
        $sql .= ")";
        
        $stmt = $pdo->query($sql);
        return $stmt->fetchAll();
        
    } catch (PDOException $e) {
        error_log("Error ejecutando procedimiento {$nombreProcedimiento}: " . $e->getMessage());
        throw new Exception("Error al ejecutar la operación en la base de datos.");
    }
}

// Función para ejecutar consultas SQL
function ejecutarConsulta($sql, $parametros = []) {
    try {
        $pdo = conectarDB();
        $stmt = $pdo->prepare($sql);
        
        foreach ($parametros as $key => $value) {
            $stmt->bindValue(":$key", $value);
        }
        
        $stmt->execute();
        return $stmt;
        
    } catch (PDOException $e) {
        error_log("Error ejecutando consulta: " . $e->getMessage());
        throw new Exception("Error al ejecutar la consulta en la base de datos.");
    }
}

// Función para manejar respuestas JSON
function enviarRespuestaJSON($data, $statusCode = 200) {
    header('Content-Type: application/json');
    http_response_code($statusCode);
    echo json_encode($data, JSON_PRETTY_PRINT);
    exit;
}

// Función para validar datos de entrada
function validarDatos($datos, $reglas) {
    $errores = [];
    
    foreach ($reglas as $campo => $regla) {
        $valor = isset($datos[$campo]) ? $datos[$campo] : null;
        
        // Validar campo requerido
        if (isset($regla['required']) && $regla['required'] && (is_null($valor) || $valor === '')) {
            $errores[$campo] = "El campo $campo es obligatorio.";
            continue;
        }
        
        // Si el campo no es requerido y está vacío, continuar
        if (is_null($valor) || $valor === '') {
            continue;
        }
        
        // Validar tipo de dato
        if (isset($regla['type'])) {
            switch ($regla['type']) {
                case 'integer':
                    if (!filter_var($valor, FILTER_VALIDATE_INT)) {
                        $errores[$campo] = "El campo $campo debe ser un número entero.";
                    }
                    break;
                case 'float':
                    if (!filter_var($valor, FILTER_VALIDATE_FLOAT)) {
                        $errores[$campo] = "El campo $campo debe ser un número decimal.";
                    }
                    break;
                case 'email':
                    if (!filter_var($valor, FILTER_VALIDATE_EMAIL)) {
                        $errores[$campo] = "El formato del email no es válido.";
                    }
                    break;
                case 'date':
                    if (!DateTime::createFromFormat('Y-m-d', $valor)) {
                        $errores[$campo] = "El formato de la fecha no es válido (YYYY-MM-DD).";
                    }
                    break;
            }
        }
        
        // Validar longitud
        if (isset($regla['max_length']) && strlen($valor) > $regla['max_length']) {
            $errores[$campo] = "El campo $campo no debe exceder {$regla['max_length']} caracteres.";
        }
        
        // Validar valor mínimo
        if (isset($regla['min']) && is_numeric($valor) && $valor < $regla['min']) {
            $errores[$campo] = "El valor de $campo debe ser mayor o igual a {$regla['min']}.";
        }
        
        // Validar valor máximo
        if (isset($regla['max']) && is_numeric($valor) && $valor > $regla['max']) {
            $errores[$campo] = "El valor de $campo debe ser menor o igual a {$regla['max']}.";
        }
        
        // Validar opciones
        if (isset($regla['options']) && !in_array($valor, $regla['options'])) {
            $errores[$campo] = "El valor de $campo no es válido. Opciones: " . implode(', ', $regla['options']);
        }
    }
    
    return $errores;
}

// Función para limpiar y sanitizar datos de entrada
function sanitizarDatos($datos) {
    $sanitizados = [];
    
    foreach ($datos as $key => $value) {
        if (is_array($value)) {
            $sanitizados[$key] = sanitizarDatos($value);
        } else {
            $sanitizados[$key] = htmlspecialchars(strip_tags(trim($value)), ENT_QUOTES, 'UTF-8');
        }
    }
    
    return $sanitizados;
}

// Función para registrar errores en el log
function registrarError($mensaje, $contexto = []) {
    $timestamp = date('Y-m-d H:i:s');
    $contextoStr = !empty($contexto) ? json_encode($contexto) : '';
    $logMessage = "[$timestamp] $mensaje $contextoStr\n";
    
    error_log($logMessage, 3, 'logs/error.log');
}

// Función para obtener datos del cliente desde la base de datos
function obtenerClientes() {
    try {
        $sql = "SELECT id_cliente, nombre || ' ' || apellido AS nombre_completo, dni, email 
                FROM clientes 
                ORDER BY apellido, nombre";
        $stmt = ejecutarConsulta($sql);
        return $stmt->fetchAll();
    } catch (Exception $e) {
        throw new Exception("Error al obtener los clientes: " . $e->getMessage());
    }
}

// Función para obtener autos disponibles
function obtenerAutosDisponibles() {
    try {
        $sql = "SELECT a.id_auto, ma.nombre || ' ' || mo.nombre || ' (' || mo.anio || ')' AS descripcion, 
                       a.precio_venta, a.color, a.stock, a.vin
                FROM autos a
                LEFT JOIN modelos mo ON a.id_modelo = mo.id_modelo
                LEFT JOIN marcas ma ON mo.id_marca = ma.id_marca
                WHERE a.disponible = true AND a.stock > 0
                ORDER BY ma.nombre, mo.nombre";
        $stmt = ejecutarConsulta($sql);
        return $stmt->fetchAll();
    } catch (Exception $e) {
        throw new Exception("Error al obtener los autos disponibles: " . $e->getMessage());
    }
}

// Función para obtener formas de pago
function obtenerFormasPago() {
    try {
        $sql = "SELECT id_forma_pago, nombre, descripcion 
                FROM formas_pago 
                WHERE activo = true 
                ORDER BY nombre";
        $stmt = ejecutarConsulta($sql);
        return $stmt->fetchAll();
    } catch (Exception $e) {
        throw new Exception("Error al obtener las formas de pago: " . $e->getMessage());
    }
}

// Función para obtener estadísticas generales
function obtenerEstadisticasGenerales() {
    try {
        $sql = "SELECT COUNT(*) AS total_ventas, 
                       COALESCE(SUM(precio_final), 0) AS total_ingresos,
                       COUNT(CASE WHEN estado = 'Completada' THEN 1 END) AS ventas_completadas,
                       (SELECT COUNT(*) FROM autos WHERE disponible = true AND stock > 0) AS autos_disponibles
                FROM ventas";
        $stmt = ejecutarConsulta($sql);
        return $stmt->fetch();
    } catch (Exception $e) {
        throw new Exception("Error al obtener las estadísticas: " . $e->getMessage());
    }
}
?>