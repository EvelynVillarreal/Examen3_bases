<?php
/**
 * API para gestión de ventas
 * Concesionario de Autos
 */

// Incluir configuración
require_once 'config.php';

// Establecer cabeceras
header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization');

// Manejar preflight request
if ($_SERVER['REQUEST_METHOD'] == 'OPTIONS') {
    http_response_code(200);
    exit;
}

try {
    // Obtener el método HTTP
    $method = $_SERVER['REQUEST_METHOD'];
    $action = $_GET['action'] ?? '';

    switch ($method) {
        case 'GET':
            handleGet($action);
            break;
        case 'POST':
            handlePost($action);
            break;
        case 'PUT':
            handlePut($action);
            break;
        case 'DELETE':
            handleDelete($action);
            break;
        default:
            enviarRespuestaJSON(['error' => 'Método no permitido'], 405);
    }
} catch (Exception $e) {
    registrarError($e->getMessage(), ['method' => $method, 'action' => $action]);
    enviarRespuestaJSON(['error' => $e->getMessage()], 500);
}

// Manejar solicitudes GET
function handleGet($action) {
    switch ($action) {
        case 'ventas':
            getVentas();
            break;
        case 'venta':
            getVenta($_GET['id'] ?? null);
            break;
        case 'clientes':
            getClientes();
            break;
        case 'autos':
            getAutos();
            break;
        case 'formas_pago':
            getFormasPago();
            break;
        case 'estadisticas':
            getEstadisticas();
            break;
        default:
            enviarRespuestaJSON(['error' => 'Acción no válida'], 400);
    }
}

// Manejar solicitudes POST
function handlePost($action) {
    switch ($action) {
        case 'venta':
            createVenta();
            break;
        default:
            enviarRespuestaJSON(['error' => 'Acción no válida'], 400);
    }
}

// Manejar solicitudes PUT
function handlePut($action) {
    switch ($action) {
        case 'venta':
            updateVenta($_GET['id'] ?? null);
            break;
        default:
            enviarRespuestaJSON(['error' => 'Acción no válida'], 400);
    }
}

// Manejar solicitudes DELETE
function handleDelete($action) {
    switch ($action) {
        case 'venta':
            deleteVenta($_GET['id'] ?? null);
            break;
        default:
            enviarRespuestaJSON(['error' => 'Acción no válida'], 400);
    }
}

// Obtener todas las ventas
function getVentas() {
    try {
        // Parámetros de filtrado
        $id_cliente = $_GET['id_cliente'] ?? null;
        $id_auto = $_GET['id_auto'] ?? null;
        $estado = $_GET['estado'] ?? null;
        $fecha_desde = $_GET['fecha_desde'] ?? null;
        $fecha_hasta = $_GET['fecha_hasta'] ?? null;
        $limite = isset($_GET['limite']) ? (int)$_GET['limite'] : 100;
        $desplazamiento = isset($_GET['desplazamiento']) ? (int)$_GET['desplazamiento'] : 0;

        // Ejecutar procedimiento almacenado
        $ventas = ejecutarProcedimiento('sp_consultar_ventas', [
            $id_cliente,
            $id_auto,
            $fecha_desde,
            $fecha_hasta,
            $estado,
            $limite,
            $desplazamiento
        ]);

        enviarRespuestaJSON([
            'success' => true,
            'data' => $ventas,
            'total' => count($ventas)
        ]);

    } catch (Exception $e) {
        enviarRespuestaJSON(['error' => $e->getMessage()], 500);
    }
}

// Obtener una venta específica
function getVenta($id) {
    if (!$id) {
        enviarRespuestaJSON(['error' => 'ID de venta requerido'], 400);
        return;
    }

    try {
        $pdo = conectarDB();
        
        // Consulta directa usando la vista
        $sql = "SELECT * FROM vista_ventas_completas WHERE id_venta = :id_venta";
        $stmt = ejecutarConsulta($sql, ['id_venta' => $id]);
        $venta = $stmt->fetch();

        if (!$venta) {
            enviarRespuestaJSON(['error' => 'Venta no encontrada'], 404);
            return;
        }

        enviarRespuestaJSON([
            'success' => true,
            'data' => $venta
        ]);

    } catch (Exception $e) {
        enviarRespuestaJSON(['error' => $e->getMessage()], 500);
    }
}

// Crear una nueva venta
function createVenta() {
    $datos = json_decode(file_get_contents('php://input'), true);

    if (!$datos) {
        enviarRespuestaJSON(['error' => 'Datos inválidos'], 400);
        return;
    }

    // Validar datos
    $reglas = [
        'id_cliente' => ['required' => true, 'type' => 'integer'],
        'id_auto' => ['required' => true, 'type' => 'integer'],
        'id_forma_pago' => ['required' => true, 'type' => 'integer'],
        'fecha_venta' => ['required' => true, 'type' => 'date'],
        'precio_final' => ['required' => true, 'type' => 'float', 'min' => 0],
        'monto_cuota_inicial' => ['type' => 'float', 'min' => 0],
        'cantidad_cuotas' => ['type' => 'integer', 'min' => 1],
        'interes' => ['type' => 'float', 'min' => 0, 'max' => 100],
        'vendedor' => ['max_length' => 50],
        'notas' => [],
        'estado' => ['options' => ['Completada', 'Pendiente']]
    ];

    $errores = validarDatos($datos, $reglas);

    if (!empty($errores)) {
        enviarRespuestaJSON(['error' => 'Datos inválidos', 'detalles' => $errores], 400);
        return;
    }

    try {
        $pdo = conectarDB();

        // Ejecutar procedimiento almacenado
        $sql = "SELECT sp_insertar_venta(
            :id_cliente,
            :id_auto,
            :id_forma_pago,
            :fecha_venta,
            :precio_final,
            :monto_cuota_inicial,
            :cantidad_cuotas,
            :interes,
            :vendedor,
            :notas
        ) AS id_venta";

        $stmt = $pdo->prepare($sql);
        
        $stmt->bindValue(':id_cliente', $datos['id_cliente']);
        $stmt->bindValue(':id_auto', $datos['id_auto']);
        $stmt->bindValue(':id_forma_pago', $datos['id_forma_pago']);
        $stmt->bindValue(':fecha_venta', $datos['fecha_venta']);
        $stmt->bindValue(':precio_final', $datos['precio_final']);
        $stmt->bindValue(':monto_cuota_inicial', $datos['monto_cuota_inicial'] ?? 0);
        $stmt->bindValue(':cantidad_cuotas', $datos['cantidad_cuotas'] ?? 1);
        $stmt->bindValue(':interes', $datos['interes'] ?? 0);
        $stmt->bindValue(':vendedor', $datos['vendedor'] ?? null);
        $stmt->bindValue(':notas', $datos['notas'] ?? null);

        $stmt->execute();
        $resultado = $stmt->fetch();

        if ($resultado && $resultado['id_venta']) {
            enviarRespuestaJSON([
                'success' => true,
                'message' => 'Venta creada exitosamente',
                'id_venta' => $resultado['id_venta']
            ]);
        } else {
            enviarRespuestaJSON(['error' => 'No se pudo crear la venta'], 500);
        }

    } catch (Exception $e) {
        enviarRespuestaJSON(['error' => $e->getMessage()], 500);
    }
}

// Actualizar una venta existente
function updateVenta($id) {
    if (!$id) {
        enviarRespuestaJSON(['error' => 'ID de venta requerido'], 400);
        return;
    }

    $datos = json_decode(file_get_contents('php://input'), true);

    if (!$datos) {
        enviarRespuestaJSON(['error' => 'Datos inválidos'], 400);
        return;
    }

    // Validar datos
    $reglas = [
        'id_cliente' => ['type' => 'integer'],
        'id_auto' => ['type' => 'integer'],
        'id_forma_pago' => ['type' => 'integer'],
        'fecha_venta' => ['type' => 'date'],
        'precio_final' => ['type' => 'float', 'min' => 0],
        'monto_cuota_inicial' => ['type' => 'float', 'min' => 0],
        'cantidad_cuotas' => ['type' => 'integer', 'min' => 1],
        'interes' => ['type' => 'float', 'min' => 0, 'max' => 100],
        'vendedor' => ['max_length' => 50],
        'notas' => [],
        'estado' => ['options' => ['Completada', 'Pendiente', 'Cancelada']]
    ];

    $errores = validarDatos($datos, $reglas);

    if (!empty($errores)) {
        enviarRespuestaJSON(['error' => 'Datos inválidos', 'detalles' => $errores], 400);
        return;
    }

    try {
        $pdo = conectarDB();

        // Ejecutar procedimiento almacenado
        $sql = "SELECT sp_actualizar_venta(
            :id_venta,
            :id_cliente,
            :id_auto,
            :id_forma_pago,
            :fecha_venta,
            :precio_final,
            :monto_cuota_inicial,
            :cantidad_cuotas,
            :interes,
            :vendedor,
            :notas,
            :estado
        ) AS resultado";

        $stmt = $pdo->prepare($sql);
        
        $stmt->bindValue(':id_venta', $id);
        $stmt->bindValue(':id_cliente', $datos['id_cliente'] ?? null);
        $stmt->bindValue(':id_auto', $datos['id_auto'] ?? null);
        $stmt->bindValue(':id_forma_pago', $datos['id_forma_pago'] ?? null);
        $stmt->bindValue(':fecha_venta', $datos['fecha_venta'] ?? null);
        $stmt->bindValue(':precio_final', $datos['precio_final'] ?? null);
        $stmt->bindValue(':monto_cuota_inicial', $datos['monto_cuota_inicial'] ?? null);
        $stmt->bindValue(':cantidad_cuotas', $datos['cantidad_cuotas'] ?? null);
        $stmt->bindValue(':interes', $datos['interes'] ?? null);
        $stmt->bindValue(':vendedor', $datos['vendedor'] ?? null);
        $stmt->bindValue(':notas', $datos['notas'] ?? null);
        $stmt->bindValue(':estado', $datos['estado'] ?? null);

        $stmt->execute();
        $resultado = $stmt->fetch();

        if ($resultado && $resultado['resultado']) {
            enviarRespuestaJSON([
                'success' => true,
                'message' => 'Venta actualizada exitosamente'
            ]);
        } else {
            enviarRespuestaJSON(['error' => 'No se pudo actualizar la venta'], 500);
        }

    } catch (Exception $e) {
        enviarRespuestaJSON(['error' => $e->getMessage()], 500);
    }
}

// Eliminar una venta
function deleteVenta($id) {
    if (!$id) {
        enviarRespuestaJSON(['error' => 'ID de venta requerido'], 400);
        return;
    }

    $forzar = $_GET['forzar'] ?? false;

    try {
        $pdo = conectarDB();

        // Ejecutar procedimiento almacenado
        $sql = "SELECT sp_eliminar_venta(:id_venta, :forzar) AS resultado";
        
        $stmt = $pdo->prepare($sql);
        $stmt->bindValue(':id_venta', $id);
        $stmt->bindValue(':forzar', $forzar);
        $stmt->execute();
        
        $resultado = $stmt->fetch();

        if ($resultado && $resultado['resultado']) {
            enviarRespuestaJSON([
                'success' => true,
                'message' => 'Venta eliminada exitosamente'
            ]);
        } else {
            enviarRespuestaJSON(['error' => 'No se pudo eliminar la venta'], 500);
        }

    } catch (Exception $e) {
        enviarRespuestaJSON(['error' => $e->getMessage()], 500);
    }
}

// Obtener clientes
function getClientes() {
    try {
        $clientes = obtenerClientes();
        enviarRespuestaJSON([
            'success' => true,
            'data' => $clientes
        ]);
    } catch (Exception $e) {
        enviarRespuestaJSON(['error' => $e->getMessage()], 500);
    }
}

// Obtener autos disponibles
function getAutos() {
    try {
        $autos = obtenerAutosDisponibles();
        enviarRespuestaJSON([
            'success' => true,
            'data' => $autos
        ]);
    } catch (Exception $e) {
        enviarRespuestaJSON(['error' => $e->getMessage()], 500);
    }
}

// Obtener formas de pago
function getFormasPago() {
    try {
        $formas_pago = obtenerFormasPago();
        enviarRespuestaJSON([
            'success' => true,
            'data' => $formas_pago
        ]);
    } catch (Exception $e) {
        enviarRespuestaJSON(['error' => $e->getMessage()], 500);
    }
}

// Obtener estadísticas
function getEstadisticas() {
    try {
        $fecha_desde = $_GET['fecha_desde'] ?? null;
        $fecha_hasta = $_GET['fecha_hasta'] ?? null;

        $estadisticas = ejecutarProcedimiento('sp_estadisticas_ventas', [
            $fecha_desde,
            $fecha_hasta
        ]);

        enviarRespuestaJSON([
            'success' => true,
            'data' => $estadisticas[0] ?? null
        ]);

    } catch (Exception $e) {
        enviarRespuestaJSON(['error' => $e->getMessage()], 500);
    }
}
?>