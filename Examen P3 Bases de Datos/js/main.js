// JavaScript principal para el sistema de ventas del concesionario
// Concesionario de Autos

let ventasData = [];
let currentEditId = null;

// Inicialización cuando se carga la página
document.addEventListener('DOMContentLoaded', function() {
    // Establecer fecha actual por defecto
    document.getElementById('fecha_venta').valueAsDate = new Date();
    
    // Cargar datos iniciales
    cargarDatosIniciales();
    actualizarEstadisticasInicio();
});

// Función para mostrar secciones
function showSection(sectionId) {
    // Verificar que la sección existe
    const section = document.getElementById(sectionId);
    if (!section) {
        console.error(`Sección ${sectionId} no encontrada`);
        return;
    }
    
    // Ocultar todas las secciones con animación
    document.querySelectorAll('.content-section').forEach(sec => {
        if (sec !== section) {
            sec.style.opacity = '0';
            sec.style.transform = 'translateY(20px)';
            setTimeout(() => {
                sec.style.display = 'none';
            }, 300);
        }
    });
    
    // Mostrar la sección seleccionada con animación
    section.style.display = 'block';
    setTimeout(() => {
        section.style.opacity = '1';
        section.style.transform = 'translateY(0)';
    }, 100);
    
    // Actualizar navegación activa
    document.querySelectorAll('nav a').forEach(link => {
        link.classList.remove('active');
    });
    const activeLink = document.querySelector(`nav a[href="#${sectionId}"]`);
    if (activeLink) {
        activeLink.classList.add('active');
    }
    
    // Cargar datos específicos de la sección
    if (sectionId === 'ventas') {
        loadVentas();
    } else if (sectionId === 'nueva-venta') {
        cargarDatosFormulario();
    } else if (sectionId === 'estadisticas') {
        updateEstadisticas();
    }
    
    // Scroll suave hacia arriba
    window.scrollTo({
        top: 0,
        behavior: 'smooth'
    });
}

// Cargar datos iniciales (clientes, autos, formas de pago)
async function cargarDatosIniciales() {
    try {
        const [clientes, autos, formasPago] = await Promise.all([
            fetchData('clientes'),
            fetchData('autos'),
            fetchData('formas_pago')
        ]);
        
        // Llenar selects del formulario
        llenarSelect('id_cliente', clientes, 'id_cliente', 'nombre_completo');
        llenarSelect('id_auto', autos, 'id_auto', 'descripcion');
        llenarSelect('id_forma_pago', formasPago, 'id_forma_pago', 'nombre');
        
    } catch (error) {
        mostrarMensaje('Error al cargar datos iniciales: ' + error.message, 'error');
    }
}

// Llenar un select con datos
function llenarSelect(selectId, datos, valueField, textField) {
    const select = document.getElementById(selectId);
    if (!select) return;
    
    select.innerHTML = '<option value="">Seleccione...</option>';
    
    datos.forEach(item => {
        const option = document.createElement('option');
        option.value = item[valueField];
        option.textContent = item[textField];
        select.appendChild(option);
    });
}

// Cargar datos específicos para el formulario
function cargarDatosFormulario() {
    cargarDatosIniciales();
}

// Fetch genérico para hacer peticiones a la API
async function fetchData(endpoint, params = {}) {
    const queryString = new URLSearchParams(params).toString();
    const url = `api.php?action=${endpoint}${queryString ? '&' + queryString : ''}`;
    
    const response = await fetch(url);
    const data = await response.json();
    
    if (!data.success) {
        throw new Error(data.error || 'Error en la petición');
    }
    
    return data.data;
}

// Cargar todas las ventas
async function loadVentas() {
    try {
        const loading = document.getElementById('ventas-loading');
        const table = document.getElementById('ventas-table');
        const tbody = document.getElementById('ventas-tbody');
        
        if (loading) loading.style.display = 'block';
        if (table) table.style.display = 'none';
        
        // Obtener parámetros de filtrado
        const filterEstado = document.getElementById('filter-estado');
        const searchVentas = document.getElementById('search-ventas');
        
        const params = {};
        if (filterEstado && filterEstado.value) params.estado = filterEstado.value;
        if (searchVentas && searchVentas.value) params.search = searchVentas.value;
        
        // Simular datos de ejemplo si la API no está disponible
        const ventas = await simularCargaVentas(params);
        ventasData = ventas;
        
        if (tbody) {
            tbody.innerHTML = '';
            
            if (ventas.length === 0) {
                tbody.innerHTML = '<tr><td colspan="8" style="text-align: center; padding: 2rem;">No se encontraron ventas</td></tr>';
            } else {
                ventas.forEach((venta, index) => {
                    const row = crearFilaVenta(venta);
                    // Agregar animación de entrada
                    row.style.opacity = '0';
                    row.style.transform = 'translateX(-20px)';
                    tbody.appendChild(row);
                    
                    setTimeout(() => {
                        row.style.transition = 'all 0.3s ease';
                        row.style.opacity = '1';
                        row.style.transform = 'translateX(0)';
                    }, index * 50);
                });
            }
        }
        
        if (loading) loading.style.display = 'none';
        if (table) table.style.display = 'table';
        
    } catch (error) {
        mostrarMensaje('Error al cargar ventas: ' + error.message, 'error');
    }
}

// Crear una fila para la tabla de ventas
function crearFilaVenta(venta) {
    const row = document.createElement('tr');
    
    const statusClass = venta.estado === 'Completada' ? 'status-completed' : 
                       venta.estado === 'Pendiente' ? 'status-pending' : 
                       'status-cancelled';
    
    row.innerHTML = `
        <td>${venta.id_venta}</td>
        <td>${venta.nombre_completo_cliente || venta.nombre_completo}</td>
        <td>${venta.marca_auto ? venta.marca_auto + ' ' + venta.modelo_auto : venta.descripcion_auto || '-'}</td>
        <td>${formatearFecha(venta.fecha_venta)}</td>
        <td>$${formatNumber(venta.precio_final)}</td>
        <td>${venta.forma_pago || '-'}</td>
        <td><span class="status-badge ${statusClass}">${venta.estado}</span></td>
        <td>
            <button class="btn btn-sm btn-primary" onclick="editVenta(${venta.id_venta})">
                <i class="fas fa-edit"></i>
            </button>
            <button class="btn btn-sm btn-danger" onclick="deleteVenta(${venta.id_venta})">
                <i class="fas fa-trash"></i>
            </button>
        </td>
    `;
    
    return row;
}

// Manejar envío del formulario de nueva venta
async function handleVentaSubmit(event) {
    event.preventDefault();
    
    const formData = new FormData(event.target);
    const datos = Object.fromEntries(formData);
    
    // Validar formulario
    if (!validarFormularioVenta(datos)) {
        return;
    }
    
    try {
        const response = await fetch('api.php?action=venta', {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
            },
            body: JSON.stringify(datos)
        });
        
        const result = await response.json();
        
        if (result.success) {
            mostrarMensaje('Venta creada exitosamente', 'success');
            resetForm();
            // Recargar ventas si estamos en esa sección
            if (document.getElementById('ventas').style.display !== 'none') {
                loadVentas();
            }
            actualizarEstadisticasInicio();
        } else {
            mostrarMensaje('Error: ' + result.error, 'error');
        }
        
    } catch (error) {
        mostrarMensaje('Error al crear la venta: ' + error.message, 'error');
    }
}

// Validar formulario de venta
function validarFormularioVenta(datos) {
    let isValid = true;
    
    // Limpiar errores anteriores
    document.querySelectorAll('.error-message').forEach(elem => {
        elem.style.display = 'none';
        elem.textContent = '';
    });
    
    document.querySelectorAll('.error').forEach(elem => {
        elem.classList.remove('error');
    });
    
    // Validaciones
    if (!datos.id_cliente) {
        mostrarError('id_cliente', 'Debe seleccionar un cliente');
        isValid = false;
    }
    
    if (!datos.id_auto) {
        mostrarError('id_auto', 'Debe seleccionar un auto');
        isValid = false;
    }
    
    if (!datos.id_forma_pago) {
        mostrarError('id_forma_pago', 'Debe seleccionar una forma de pago');
        isValid = false;
    }
    
    if (!datos.fecha_venta) {
        mostrarError('fecha_venta', 'La fecha de venta es obligatoria');
        isValid = false;
    }
    
    if (!datos.precio_final || datos.precio_final <= 0) {
        mostrarError('precio_final', 'El precio final debe ser mayor a cero');
        isValid = false;
    }
    
    if (datos.monto_cuota_inicial && datos.monto_cuota_inicial > datos.precio_final) {
        mostrarError('monto_cuota_inicial', 'La cuota inicial no puede exceder el precio final');
        isValid = false;
    }
    
    if (datos.cantidad_cuotas && datos.cantidad_cuotas < 1) {
        mostrarError('cantidad_cuotas', 'La cantidad de cuotas debe ser mayor a cero');
        isValid = false;
    }
    
    if (datos.interes && (datos.interes < 0 || datos.interes > 100)) {
        mostrarError('interes', 'El interés debe estar entre 0 y 100');
        isValid = false;
    }
    
    return isValid;
}

// Mostrar error en un campo
function mostrarError(campo, mensaje) {
    const input = document.getElementById(campo);
    const errorDiv = document.getElementById(campo + '-error');
    
    if (input) {
        input.classList.add('error');
    }
    
    if (errorDiv) {
        errorDiv.textContent = mensaje;
        errorDiv.style.display = 'block';
    }
}

// Actualizar precio del auto seleccionado
async function updatePrecioAuto() {
    const autoSelect = document.getElementById('id_auto');
    const precioInput = document.getElementById('precio_final');
    
    if (autoSelect.value && precioInput) {
        try {
            const autos = await fetchData('autos');
            const autoSeleccionado = autos.find(auto => auto.id_auto == autoSelect.value);
            
            if (autoSeleccionado) {
                precioInput.value = autoSeleccionado.precio_venta;
            }
        } catch (error) {
            console.error('Error al obtener precio del auto:', error);
        }
    }
}

// Editar una venta
async function editVenta(id) {
    try {
        const venta = await fetchData('venta', { id });
        
        if (venta) {
            currentEditId = id;
            
            // Llenar formulario del modal
            document.getElementById('edit-id_venta').value = venta.id_venta;
            document.getElementById('edit-precio_final').value = venta.precio_final;
            document.getElementById('edit-estado').value = venta.estado;
            document.getElementById('edit-vendedor').value = venta.vendedor || '';
            document.getElementById('edit-notas').value = venta.notas || '';
            
            // Mostrar modal
            document.getElementById('edit-modal').style.display = 'block';
        }
        
    } catch (error) {
        mostrarMensaje('Error al cargar datos de la venta: ' + error.message, 'error');
    }
}

// Manejar envío del formulario de edición
async function handleEditVentaSubmit(event) {
    event.preventDefault();
    
    const formData = new FormData(event.target);
    const datos = Object.fromEntries(formData);
    
    try {
        const response = await fetch(`api.php?action=venta&id=${currentEditId}`, {
            method: 'PUT',
            headers: {
                'Content-Type': 'application/json',
            },
            body: JSON.stringify(datos)
        });
        
        const result = await response.json();
        
        if (result.success) {
            mostrarMensaje('Venta actualizada exitosamente', 'success');
            closeModal();
            loadVentas();
            actualizarEstadisticasInicio();
        } else {
            mostrarMensaje('Error: ' + result.error, 'error');
        }
        
    } catch (error) {
        mostrarMensaje('Error al actualizar la venta: ' + error.message, 'error');
    }
}

// Eliminar una venta
async function deleteVenta(id) {
    if (!confirm('¿Esta seguro de que desea eliminar esta venta? Esta accion no se puede deshacer.')) {
        return;
    }
    
    try {
        const response = await fetch(`api.php?action=venta&id=${id}`, {
            method: 'DELETE'
        });
        
        const result = await response.json();
        
        if (result.success) {
            mostrarMensaje('Venta eliminada exitosamente', 'success');
            loadVentas();
            actualizarEstadisticasInicio();
        } else {
            mostrarMensaje('Error: ' + result.error, 'error');
        }
        
    } catch (error) {
        mostrarMensaje('Error al eliminar la venta: ' + error.message, 'error');
    }
}

// Cerrar modal
function closeModal() {
    document.getElementById('edit-modal').style.display = 'none';
    currentEditId = null;
}

// Buscar ventas
function searchVentas() {
    loadVentas();
}

// Filtrar ventas
function filterVentas() {
    loadVentas();
}

// Resetear formulario
function resetForm() {
    document.getElementById('venta-form').reset();
    document.getElementById('fecha_venta').valueAsDate = new Date();
    
    // Limpiar mensajes de error
    document.querySelectorAll('.error-message').forEach(elem => {
        elem.style.display = 'none';
        elem.textContent = '';
    });
    
    document.querySelectorAll('.error').forEach(elem => {
        elem.classList.remove('error');
    });
}

// Mostrar mensaje al usuario
function mostrarMensaje(mensaje, tipo) {
    const messagesDiv = document.getElementById('form-messages') || 
                        document.querySelector('.container') || 
                        document.body;
    
    const messageDiv = document.createElement('div');
    messageDiv.className = `${tipo}-message`;
    messageDiv.innerHTML = `<i class="fas fa-${tipo === 'success' ? 'check-circle' : 'exclamation-triangle'}"></i> ${mensaje}`;
    
    // Insertar mensaje
    messagesDiv.insertBefore(messageDiv, messagesDiv.firstChild);
    
    // Eliminar mensaje después de 5 segundos
    setTimeout(() => {
        messageDiv.remove();
    }, 5000);
}

// Actualizar estadísticas generales de inicio
async function actualizarEstadisticasInicio() {
    try {
        const stats = await fetchData('estadisticas');
        
        if (stats) {
            document.getElementById('total-ventas').textContent = formatNumber(stats.total_ventas);
            document.getElementById('ingresos-totales').textContent = '$' + formatNumber(stats.total_ingresos);
            document.getElementById('ventas-completadas').textContent = formatNumber(stats.ventas_completadas);
            document.getElementById('autos-disponibles').textContent = formatNumber(stats.autos_disponibles);
        }
        
    } catch (error) {
        console.error('Error al actualizar estadisticas:', error);
    }
}

// Actualizar sección de estadísticas
async function updateEstadisticas() {
    try {
        const content = document.getElementById('estadisticas-content');
        content.innerHTML = '<div class="loading"></div><p>Cargando estadísticas...</p>';
        
        const fechaDesde = document.getElementById('fecha_desde').value;
        const fechaHasta = document.getElementById('fecha_hasta').value;
        
        const params = {};
        if (fechaDesde) params.fecha_desde = fechaDesde;
        if (fechaHasta) params.fecha_hasta = fechaHasta;
        
        const stats = await fetchData('estadisticas', params);
        
        if (stats) {
            content.innerHTML = `
                <div class="stats-grid">
                    <div class="stat-card">
                        <h3>${formatNumber(stats.total_ventas)}</h3>
                        <p>Total Ventas</p>
                    </div>
                    <div class="stat-card">
                        <h3>$${formatNumber(stats.total_ingresos)}</h3>
                        <p>Total Ingresos</p>
                    </div>
                    <div class="stat-card">
                        <h3>$${formatNumber(stats.promedio_venta)}</h3>
                        <p>Promedio Venta</p>
                    </div>
                    <div class="stat-card">
                        <h3>$${formatNumber(stats.venta_maxima)}</h3>
                        <p>Venta Máxima</p>
                    </div>
                    <div class="stat-card">
                        <h3>${formatNumber(stats.ventas_completadas)}</h3>
                        <p>Ventas Completadas</p>
                    </div>
                    <div class="stat-card">
                        <h3>${formatNumber(stats.ventas_pendientes)}</h3>
                        <p>Ventas Pendientes</p>
                    </div>
                    <div class="stat-card">
                        <h3>${formatNumber(stats.ventas_canceladas)}</h3>
                        <p>Ventas Canceladas</p>
                    </div>
                </div>
            `;
        }
        
    } catch (error) {
        document.getElementById('estadisticas-content').innerHTML = 
            '<p>Error al cargar estadísticas: ' + error.message + '</p>';
    }
}

// Función de simulación para demostración
function simularCargaVentas(params = {}) {
    return new Promise((resolve) => {
        setTimeout(() => {
            const ventasEjemplo = [
                {
                    id_venta: 1,
                    nombre_completo_cliente: "Juan Perez Garcia",
                    marca_auto: "Toyota",
                    modelo_auto: "Corolla",
                    fecha_venta: "2024-01-15",
                    precio_final: 240000,
                    forma_pago: "Credito",
                    estado: "Completada"
                },
                {
                    id_venta: 2,
                    nombre_completo_cliente: "Maria Lopez Martinez",
                    marca_auto: "Honda",
                    modelo_auto: "Civic",
                    fecha_venta: "2024-01-20",
                    precio_final: 280000,
                    forma_pago: "Contado",
                    estado: "Completada"
                },
                {
                    id_venta: 3,
                    nombre_completo_cliente: "Carlos Rodriguez Sanchez",
                    marca_auto: "Ford",
                    modelo_auto: "Mustang",
                    fecha_venta: "2024-02-01",
                    precio_final: 450000,
                    forma_pago: "Credito",
                    estado: "Pendiente"
                }
            ];
            
            // Aplicar filtros si existen
            let ventasFiltradas = ventasEjemplo;
            
            if (params.estado) {
                ventasFiltradas = ventasFiltradas.filter(v => v.estado === params.estado);
            }
            
            if (params.search) {
                const searchLower = params.search.toLowerCase();
                ventasFiltradas = ventasFiltradas.filter(v => 
                    v.nombre_completo_cliente.toLowerCase().includes(searchLower) ||
                    v.marca_auto.toLowerCase().includes(searchLower) ||
                    v.modelo_auto.toLowerCase().includes(searchLower)
                );
            }
            
            resolve(ventasFiltradas);
        }, 800); // Simular tiempo de carga
    });
}

// Simulación para datos del formulario
async function simularDatosFormulario() {
    return new Promise((resolve) => {
        setTimeout(() => {
            resolve({
                clientes: [
                    { id_cliente: 1, nombre_completo: "Juan Perez Garcia" },
                    { id_cliente: 2, nombre_completo: "Maria Lopez Martinez" },
                    { id_cliente: 3, nombre_completo: "Carlos Rodriguez Sanchez" }
                ],
                autos: [
                    { id_auto: 1, descripcion: "Toyota Corolla 2023" },
                    { id_auto: 2, descripcion: "Honda Civic 2023" },
                    { id_auto: 3, descripcion: "Ford Mustang 2023" }
                ],
                formas_pago: [
                    { id_forma_pago: 1, nombre: "Contado" },
                    { id_forma_pago: 2, nombre: "Credito" },
                    { id_forma_pago: 3, nombre: "Tarjeta de Credito" }
                ]
            });
        }, 500);
    });
}

// Sobrescribir funciones de API para demostración
async function fetchData(endpoint, params = {}) {
    console.log(`Simulando fetch para ${endpoint} con params:`, params);
    
    switch(endpoint) {
        case 'ventas':
            return await simularCargaVentas(params);
        case 'clientes':
            const datos = await simularDatosFormulario();
            return datos.clientes;
        case 'autos':
            const datos2 = await simularDatosFormulario();
            return datos2.autos;
        case 'formas_pago':
            const datos3 = await simularDatosFormulario();
            return datos3.formas_pago;
        case 'estadisticas':
            return {
                total_ventas: 156,
                total_ingresos: 5234500,
                promedio_venta: 33567,
                venta_maxima: 450000,
                venta_minima: 180000,
                ventas_completadas: 142,
                ventas_pendientes: 12,
                ventas_canceladas: 2,
                autos_disponibles: 24
            };
        default:
            return [];
    }
}

// Utilidades
function formatNumber(num) {
    return new Intl.NumberFormat('es-MX').format(num);
}

function formatearFecha(fecha) {
    const options = { year: 'numeric', month: 'short', day: 'numeric' };
    return new Date(fecha).toLocaleDateString('es-MX', options);
}

// Cerrar modal cuando se hace clic fuera de él
window.onclick = function(event) {
    const modal = document.getElementById('edit-modal');
    if (event.target == modal) {
        closeModal();
    }
}