# 📘 Guía Completa de Despliegue — NexShop E-Commerce en AWS
### Proyecto Final — Infraestructura III | Universidad ICESI

> **Repositorio:** `ProyectoFinal_InfraIII`  
> **Plataforma:** AWS Sandbox (Academy)  
> **Herramienta principal:** AWS CloudFormation (IaC)

---

## 📋 Tabla de Contenidos
1. [¿Qué vamos a construir?](#1-qué-vamos-a-construir)
2. [Conceptos clave explicados desde cero](#2-conceptos-clave-explicados-desde-cero)
3. [Estructura del repositorio](#3-estructura-del-repositorio)
4. [Entregables del proyecto](#4-entregables-del-proyecto)
5. [Diseño de la red — IPs y subredes](#5-diseño-de-la-red--ips-y-subredes)
6. [Preparación antes de AWS](#6-preparación-antes-de-aws)
7. [Despliegue en AWS Sandbox — Paso a Paso](#7-despliegue-en-aws-sandbox--paso-a-paso)
8. [Verificación de que todo funciona](#8-verificación-de-que-todo-funciona)
9. [Cómo conectarse a las instancias (SSM)](#9-cómo-conectarse-a-las-instancias-ssm)
10. [Rolling Updates — Actualizar el código sin caídas](#10-rolling-updates--actualizar-el-código-sin-caídas)
11. [Justificación de Base de Datos: MySQL vs NoSQL](#11-justificación-de-base-de-datos-mysql-vs-nosql)
12. [Guía de Monitoreo CloudWatch](#12-guía-de-monitoreo-cloudwatch)
13. [Cronograma del Proyecto](#13-cronograma-del-proyecto)
14. [Solución de Problemas Comunes](#14-solución-de-problemas-comunes)

---

## 1. ¿Qué vamos a construir?

Vamos a desplegar **NexShop**, una plataforma de comercio electrónico completa en AWS. La arquitectura tiene estas capas:

```
INTERNET
    │
    ▼
[Application Load Balancer] ← subred PÚBLICA
    │
    ▼
[EC2 App Instances - Node.js/Express] ← subred PRIVADA
    │
    ▼
[RDS MySQL] ← subred PRIVADA (más profunda)

+ [Bastion Host] ← subred PÚBLICA (acceso admin via SSM)
+ [CloudWatch + SNS] ← monitoreo y alertas
```

**Funcionalidades del e-commerce:**
- Catálogo de productos
- Carrito de compras
- Proceso de pago (simulado)
- Registro/login de usuarios

**Restricciones del Sandbox:**
- Máximo **9 instancias EC2** en total
- RDS: **db.t3.micro**, **sin Multi-AZ**
- IAM: **Read-only** (usamos `LabInstanceProfile` preexistente)
- Route53: **sin registro de dominios**

---

## 2. Conceptos clave explicados desde cero

### ¿Qué es una VPC?
Una **VPC (Virtual Private Cloud)** es una red privada que tú controlas dentro de AWS. Imagínala como el edificio donde vive toda tu infraestructura. Nadie de afuera puede entrar a menos que tú lo permitas explícitamente.

### ¿Qué es una subred?
Una **subred** es una división dentro de tu VPC, como pisos del edificio. Hay dos tipos:
- **Pública**: tiene acceso directo a internet. Aquí va el ALB y el Bastion.
- **Privada**: no tiene acceso directo a internet. Aquí van las instancias de la app y la BD. Más segura.

### ¿Qué es un CIDR? (las IPs como 10.0.1.0/24)
El **CIDR** define el rango de IPs de una red. 
- `10.0.0.0/16` → 65,536 IPs disponibles (toda la VPC)
- `10.0.1.0/24` → 256 IPs (una subred específica)
- El número después de `/` indica cuántos bits están fijos. Más grande el número = menos IPs disponibles.

### ¿Qué es un Security Group?
Es un **firewall virtual** para cada recurso. Defines exactamente qué tráfico puede entrar (inbound) y salir (outbound). En nuestra arquitectura:
- El ALB acepta tráfico HTTP (80) desde cualquier IP de internet.
- Las instancias App solo aceptan tráfico en el puerto 3000 **desde el ALB** (no desde internet directo).
- RDS solo acepta conexiones MySQL (3306) **desde las instancias App**.

### ¿Qué es CloudFormation?
Es el servicio de AWS que te permite definir **toda tu infraestructura como código YAML**. En lugar de hacer clic en la consola manualmente, escribes un archivo YAML y AWS crea todo automáticamente. Esto se llama **IaC (Infrastructure as Code)**.

### ¿Qué es un ALB?
Un **Application Load Balancer** recibe el tráfico de internet y lo distribuye entre todas las instancias EC2 disponibles. Si una instancia falla, el ALB deja de enviarle tráfico. Así la app siempre está disponible.

### ¿Qué es un ASG?
Un **Auto Scaling Group** mantiene un número de instancias EC2 activas. Si la CPU sube mucho, crea más instancias automáticamente. Si la carga baja, elimina las que sobran para ahorrar costos.

---

## 3. Estructura del Repositorio

```
ProyectoFinal_InfraIII/
│
├── README.md                        ← Descripción general del proyecto
│
├── infrastructure/
│   └── main-stack.yaml              ← ⭐ Template CloudFormation PRINCIPAL
│
├── scripts/
│   ├── deploy.sh                    ← Script de despliegue automatizado
│   └── rolling-update.sh            ← Script para actualizar sin caídas
│
├── docs/
│   ├── guia-completa.md             ← Este documento (guía de despliegue)
│   ├── plan-proyecto.md             ← Plan de proyecto
│   └── arquitectura-diagrama.md     ← Diagrama de arquitectura
│
└── app/                             ← (se agrega en la Fase 2)
    ├── package.json
    ├── app.js
    ├── routes/
    ├── models/
    └── public/
```

---

## 4. Entregables del Proyecto

Según la rúbrica, debes entregar:

| Entregable | Archivo | Estado |
|---|---|---|
| Template CloudFormation | `infrastructure/main-stack.yaml` | ✅ Listo |
| Guía de despliegue | `docs/guia-completa.md` | ✅ Listo |
| Scripts de configuración | `scripts/deploy.sh` | ✅ Listo |
| Plan de proyecto | `docs/plan-proyecto.md` | 📝 Pendiente |
| Código de la aplicación | `app/` | 🔄 Fase 2 |
| Presentación | `.pptx` | 🔄 Fase Final |

---

## 5. Diseño de la Red — IPs y subredes

### ¿Por qué estas IPs?

Usamos el rango **10.0.0.0/16** para la VPC porque:
1. Es un rango de IP privado estándar (no enruta en internet).
2. Nos da 65,536 IPs, más que suficiente.
3. Es el rango más común en arquitecturas AWS y fácil de recordar.

### Tabla de subredes

| Subred | CIDR | Zona AZ | Tipo | ¿Qué vive aquí? |
|--------|------|---------|------|-----------------|
| Public Subnet 1 | `10.0.1.0/24` | AZ-a | Pública | ALB + Bastion Host |
| Public Subnet 2 | `10.0.2.0/24` | AZ-b | Pública | ALB (requiere 2 AZ) |
| Private App Subnet 1 | `10.0.3.0/24` | AZ-a | Privada | EC2 App Node.js |
| Private App Subnet 2 | `10.0.4.0/24` | AZ-b | Privada | EC2 App Node.js |
| Private DB Subnet 1 | `10.0.5.0/24` | AZ-a | Privada | RDS MySQL |
| Private DB Subnet 2 | `10.0.6.0/24` | AZ-b | Privada | RDS (subnet group) |

### ¿Por qué 2 zonas de disponibilidad?
AWS divide cada región en **Zonas de Disponibilidad (AZ)**, que son centros de datos físicamente separados. Si AZ-a tiene un problema eléctrico, AZ-b sigue funcionando. El ALB **obligatoriamente** necesita estar en 2 AZ.

### Conteo de instancias EC2 (respetando el límite de 9)

| Recurso | Cantidad |
|---------|----------|
| Bastion Host | 1 |
| App Instances (desired) | 2 |
| App Instances (max escalado) | 6 |
| **Total máximo** | **7** |
| Límite del Sandbox | 9 |
| **Margen de seguridad** | **2** |

---

## 6. Preparación antes de AWS

### 6.1 Instalar Git en tu computador

Si no tienes Git instalado:
- **Windows**: Descarga desde https://git-scm.com/download/win e instálalo.
- **Mac**: Abre Terminal y escribe `git --version`. Si no está, instala Xcode Command Line Tools.
- **Linux**: `sudo apt install git` o `sudo yum install git`

### 6.2 Crear el repositorio en GitHub

1. Ve a **https://github.com** e inicia sesión (o crea una cuenta).
2. Haz clic en el botón verde **"New"** (esquina superior izquierda).
3. En **Repository name** escribe exactamente: `ProyectoFinal_InfraIII`
4. Selecciona **Private** (el profesor puede ver repositorios privados si lo agregas).
5. Marca la casilla **"Add a README file"**.
6. Haz clic en **"Create repository"**.

### 6.3 Clonar el repositorio en tu computador

Abre una terminal (Command Prompt en Windows, Terminal en Mac/Linux) y escribe:

```bash
# Reemplaza TU_USUARIO con tu nombre de usuario de GitHub
git clone https://github.com/TU_USUARIO/ProyectoFinal_InfraIII.git

# Entrar al directorio
cd ProyectoFinal_InfraIII
```

### 6.4 Crear la estructura de carpetas

```bash
mkdir infrastructure
mkdir scripts
mkdir docs
mkdir app
```

### 6.5 Copiar los archivos del proyecto

1. Copia el archivo `main-stack.yaml` dentro de la carpeta `infrastructure/`
2. Copia `guia-completa.md` dentro de `docs/`
3. Copia `deploy.sh` dentro de `scripts/`

### 6.6 Subir los archivos a GitHub

```bash
# Añadir todos los archivos al staging
git add .

# Crear el primer commit con un mensaje descriptivo
git commit -m "feat: agregar infraestructura CloudFormation inicial - NexShop"

# Subir al repositorio remoto
git push origin main
```

---

## 7. Despliegue en AWS Sandbox — Paso a Paso

> ⚠️ **IMPORTANTE**: Cada vez que inicies una nueva sesión en el Sandbox de AWS Academy, la sesión dura máximo **4 horas**. Si el stack aún no ha terminado, las credenciales expirarán y el stack quedará en error. Verifica que tienes tiempo suficiente antes de empezar.

### PASO 1: Iniciar sesión en el Sandbox de AWS

1. Ve al portal de **AWS Academy** (el link que te da tu profesor).
2. Haz clic en **"Launch AWS Academy Learner Lab"** o similar.
3. Haz clic en **"Start Lab"** (espera a que el indicador se ponga en verde ✅).
4. Haz clic en **"AWS"** (el link con el logo de AWS) para abrir la consola de AWS.

### PASO 2: Verificar la región

Una vez en la consola de AWS:
1. En la esquina superior derecha verás el nombre de una región (ej: "N. Virginia").
2. **MUY IMPORTANTE**: Anota en qué región estás trabajando. Usaremos siempre la misma.
3. El Sandbox generalmente usa **us-east-1 (N. Virginia)** por defecto. Usa esa.

### PASO 3: Ir al servicio CloudFormation

1. En la barra de búsqueda superior de la consola AWS, escribe **"CloudFormation"**.
2. Haz clic en el resultado "CloudFormation".
3. Verás la pantalla principal de CloudFormation donde aparecen los stacks.

### PASO 4: Crear el Stack

1. Haz clic en el botón naranja **"Create stack"**.
2. Selecciona **"With new resources (standard)"**.

### PASO 5: Cargar el template

1. En la sección **"Specify template"**, selecciona **"Upload a template file"**.
2. Haz clic en **"Choose file"**.
3. Navega en tu computador hasta la carpeta `ProyectoFinal_InfraIII/infrastructure/`.
4. Selecciona el archivo **`main-stack.yaml`**.
5. Haz clic en **"Next"**.

### PASO 6: Configurar los parámetros del Stack

Verás una pantalla con varios campos para llenar. Llénalos así:

| Campo | Valor a ingresar |
|-------|-----------------|
| **Stack name** | `nexshop-stack` |
| **EnvironmentName** | `nexshop` |
| **DBUsername** | `nexshopadmin` |
| **DBPassword** | Elige una contraseña segura, ej: `NexShop2024!` (mínimo 8 caracteres) |
| **DBName** | `nexshop_db` |
| **NotificationEmail** | Tu correo de universidad o personal |
| **AsgMinInstances** | `1` |
| **AsgDesiredInstances** | `2` |
| **AsgMaxInstances** | `6` |

> ⚠️ **Guarda la DBPassword en un lugar seguro**. La necesitarás para conectarte a la BD.

Haz clic en **"Next"**.

### PASO 7: Configurar opciones del Stack

1. En esta pantalla, baja hasta encontrar la sección **"Tags"**.
2. Agrega un tag: Clave = `Project`, Valor = `NexShop`.
3. Agrega otro: Clave = `Course`, Valor = `InfraIII`.
4. Deja todo lo demás por defecto.
5. Haz clic en **"Next"**.

### PASO 8: Revisar y confirmar

1. Baja hasta el final de la página.
2. Verás una casilla que dice **"I acknowledge that AWS CloudFormation might create IAM resources"**. Márcala.
3. Haz clic en **"Submit"** (o "Create stack").

### PASO 9: Esperar a que el Stack se cree

Ahora viene la espera. CloudFormation creará todos los recursos en orden:

1. Regresa a la pantalla principal de CloudFormation.
2. Verás tu stack `nexshop-stack` con estado **"CREATE_IN_PROGRESS"**.
3. Haz clic en el nombre del stack para ver el detalle.
4. Ve a la pestaña **"Events"** para ver en tiempo real qué recursos se están creando.

**Tiempo estimado total: 15-25 minutos** (RDS tarda bastante, ~15 minutos por sí solo).

El orden de creación será aproximadamente:
```
VPC → Subredes → Internet Gateway → Elastic IP → NAT Gateway → 
Route Tables → Security Groups → Bastion Host → ALB → Target Group → 
Listener → RDS (más lento) → Launch Template → ASG → CloudWatch → SNS
```

5. Cuando el estado cambie a **"CREATE_COMPLETE"** en color verde ✅, ¡todo está listo!

---

## 8. Verificación de que todo funciona

### 8.1 Obtener la URL de la aplicación

1. Con el stack en estado `CREATE_COMPLETE`, ve a la pestaña **"Outputs"** del stack.
2. Busca el output llamado **`WebsiteURL`**.
3. Copia el valor. Será algo como:
   ```
   http://nexshop-alb-1234567890.us-east-1.elb.amazonaws.com
   ```

### 8.2 Probar en el navegador

1. Abre tu navegador (Chrome, Firefox, etc.).
2. Pega la URL en la barra de direcciones y presiona Enter.
3. Deberías ver una respuesta JSON como:
   ```json
   {
     "message": "NexShop API - Bienvenido",
     "version": "1.0.0",
     "endpoints": ["/health", "/api/products", "/api/users", "/api/cart"]
   }
   ```
4. Ahora prueba el health check añadiendo `/health` al final de la URL:
   ```
   http://nexshop-alb-xxxxxxxx.us-east-1.elb.amazonaws.com/health
   ```
   Deberías ver:
   ```json
   {
     "status": "OK",
     "service": "NexShop API",
     "database": "Connected",
     "timestamp": "2025-01-01T00:00:00.000Z"
   }
   ```

### 8.3 Verificar las instancias EC2

1. En la consola AWS, busca **"EC2"** en la barra de búsqueda.
2. Haz clic en **"Instances"** en el menú izquierdo.
3. Deberías ver:
   - `nexshop-bastion` — Estado: **Running** ✅
   - `nexshop-app` (x2) — Estado: **Running** ✅

### 8.4 Verificar el ALB y el Target Group

1. En el menú izquierdo de EC2, baja hasta **"Load Balancing"** → **"Target Groups"**.
2. Haz clic en `nexshop-tg`.
3. Ve a la pestaña **"Targets"**.
4. Verás las 2 instancias de la app. Deben estar en estado **"healthy"** 💚.

> Si están en "initial", espera 2-3 minutos y refresca. Las instancias necesitan tiempo para arrancar Node.js.

### 8.5 Verificar RDS

1. En la consola AWS, busca **"RDS"**.
2. Haz clic en **"Databases"**.
3. Verás `nexshop-mysql`. Estado: **"Available"** ✅.
4. Haz clic en el nombre para ver el **Endpoint** (la dirección de la BD).

### 8.6 Confirmar la suscripción de SNS (correo)

1. Busca en tu correo electrónico un email de `AWS Notifications`.
2. El asunto será: `AWS Notification - Subscription Confirmation`.
3. Haz clic en el link **"Confirm subscription"**.
4. A partir de ahora recibirás alertas de CloudWatch en ese correo.

---

## 9. Cómo conectarse a las instancias (SSM)

Como el Sandbox no permite SSH tradicional, usamos **AWS Systems Manager Session Manager**. Es más seguro porque no necesitas abrir el puerto 22 ni tener llaves SSH.

### Conectarse al Bastion Host

1. Ve a la consola de AWS → **"Systems Manager"** (búscalo en la barra).
2. En el menú izquierdo, busca **"Session Manager"**.
3. Haz clic en **"Start session"**.
4. Verás una lista de instancias. Selecciona `nexshop-bastion`.
5. Haz clic en **"Start session"**.
6. Se abrirá una terminal en el navegador. Ahora estás dentro del Bastion Host.

### Conectarse a una instancia de la App (para debug)

Desde la misma pantalla de Session Manager, selecciona cualquiera de las instancias `nexshop-app`.

Una vez dentro, puedes ver los logs de la aplicación:
```bash
# Ver logs del UserData (qué pasó cuando arrancó)
sudo cat /var/log/nexshop-userdata.log

# Ver logs de la aplicación Node.js en tiempo real
sudo pm2 logs nexshop

# Ver el estado de PM2
sudo pm2 status

# Ver si Node.js está corriendo en el puerto 3000
sudo netstat -tlnp | grep 3000

# Probar la app localmente desde dentro de la instancia
curl http://localhost:3000/health
```

### Conectarse a RDS desde el Bastion Host

Desde la terminal del Bastion Host:
```bash
# Reemplaza ENDPOINT_RDS con el endpoint que ves en los Outputs del stack
mysql -h ENDPOINT_RDS -u nexshopadmin -p nexshop_db

# Ingresa la contraseña cuando te la pida
# Una vez dentro:
SHOW TABLES;
SELECT VERSION();
EXIT;
```

---

## 10. Rolling Updates — Actualizar el código sin caídas

Un **Rolling Update** es una estrategia para actualizar la aplicación **sin que los usuarios noten ninguna interrupción**. El ALB sigue enviando tráfico a las instancias que están OK mientras se actualiza una a la vez.

### ¿Cómo funciona?

```
Estado inicial: [App v1] [App v1]  ← ambas respondiendo al ALB
                    │
                    ▼
Paso 1: Sacar del LB: [App v1 (fuera)] [App v1]  ← el ALB solo usa la segunda
Paso 2: Actualizar:   [App v2 (dentro)] [App v1]  ← primer servidor ya tiene v2
Paso 3: Sacar del LB: [App v2] [App v1 (fuera)]  ← ahora el ALB solo usa v2
Paso 4: Actualizar:   [App v2] [App v2]           ← ambas en v2 ✅
```

### Método 1: Rolling Update via AWS CLI (recomendado)

```bash
# 1. Actualizar el código en S3 o desplegar nueva versión
# (asumiendo que el codigo nuevo está en GitHub)

# 2. Crear una nueva versión del Launch Template con el nuevo UserData
aws ec2 create-launch-template-version \
  --launch-template-name nexshop-lt \
  --source-version '$Latest' \
  --launch-template-data '{"UserData":"NUEVO_USERDATA_BASE64"}'

# 3. Iniciar el Rolling Update en el ASG
aws autoscaling start-instance-refresh \
  --auto-scaling-group-name nexshop-asg \
  --preferences '{"MinHealthyPercentage": 50, "InstanceWarmup": 300}'
```

### Método 2: Rolling Update Manual desde la Consola

1. Ve a **EC2** → **Auto Scaling Groups** → clic en `nexshop-asg`.
2. Ve a la pestaña **"Instance refresh"**.
3. Haz clic en **"Start instance refresh"**.
4. Configura:
   - **Min healthy percentage**: `50%` (siempre habrá al menos 1 instancia OK)
   - **Instance warmup**: `300` segundos
5. Haz clic en **"Start"**.
6. CloudWatch mostrará cómo va el proceso. El ALB automáticamente redirige el tráfico.

### ¿Qué pasa si algo sale mal?

Si la nueva versión tiene errores, puedes hacer un **rollback**:
```bash
# Volver a la version anterior del Launch Template
aws autoscaling update-auto-scaling-group \
  --auto-scaling-group-name nexshop-asg \
  --launch-template LaunchTemplateName=nexshop-lt,Version=NUMERO_VERSION_ANTERIOR

# Iniciar otro instance refresh para volver a la versión buena
aws autoscaling start-instance-refresh \
  --auto-scaling-group-name nexshop-asg \
  --preferences '{"MinHealthyPercentage": 50}'
```

---

## 11. Justificación de Base de Datos: MySQL vs NoSQL

### ¿Por qué RDS MySQL para este e-commerce?

Un e-commerce tiene datos que tienen **relaciones claras** entre sí:

```
Usuario (1) ──────── hace ──────── (N) Órdenes
Orden (1) ─────────── contiene ─── (N) Items
Producto (1) ──────── está en ───── (N) Items
```

Esta estructura se llama **datos relacionales** y es exactamente para lo que fue diseñado SQL.

### Comparativa: MySQL (SQL) vs NoSQL

| Criterio | MySQL (RDS) ✅ | MongoDB (NoSQL) ❌ |
|----------|---------------|-------------------|
| **Transacciones ACID** | Sí. Si una compra falla a mitad, se revierte todo. | Limitado en versiones anteriores. |
| **Relaciones entre datos** | Joins eficientes entre usuarios, productos, órdenes. | Requiere denormalizar o hacer múltiples queries. |
| **Consistencia de datos** | Muy alta. Un producto no puede tener precio NULL. | Flexible pero sin esquema fijo (propenso a errores). |
| **Consultas complejas** | SQL es ideal: `SELECT * FROM orders WHERE user_id = ?` | Más complejo para queries multi-colección. |
| **Curva de aprendizaje** | SQL es estándar en la industria. | Requiere aprender MongoDB Query Language. |
| **Caso de uso ideal** | E-commerce, banca, ERP ✅ | Redes sociales, IoT, catálogos con esquema variable |
| **Integración con Sequelize** | Nativa y madura. | Mongoose (diferente ORM). |

### ¿En qué caso usaríamos NoSQL en este proyecto?

Si el e-commerce tuviera:
- **Reseñas de productos con campos variables** (cada producto tiene campos diferentes).
- **Carritos de compras en tiempo real** (Redis sería ideal por velocidad).
- **Catálogo de millones de productos con búsqueda de texto** (Elasticsearch).

**Conclusión**: Para las operaciones core del e-commerce (usuarios, órdenes, pagos), MySQL es la elección correcta por la consistencia y las transacciones ACID.

---

## 12. Guía de Monitoreo CloudWatch

### Ver las alarmas

1. Ve a la consola AWS → **"CloudWatch"**.
2. En el menú izquierdo, haz clic en **"Alarms"** → **"All alarms"**.
3. Verás 3 alarmas:
   - `nexshop-cpu-alta` — Se activa si CPU > 70% por 10 minutos.
   - `nexshop-alb-errores-5xx` — Se activa si hay más de 10 errores 5XX por minuto.
   - `nexshop-instancias-sin-salud` — Se activa si no hay instancias saludables.

### Ver métricas en tiempo real

1. En CloudWatch → **"Dashboards"** → **"Create dashboard"**.
2. Nómbralo `NexShop-Dashboard`.
3. Agrega widgets para:
   - **CPU Utilization** del ASG.
   - **RequestCount** del ALB.
   - **HealthyHostCount** del Target Group.
   - **DatabaseConnections** del RDS.

### Ver logs de la aplicación

Para ver los logs de Node.js directamente en CloudWatch (requiere configuración adicional del CloudWatch Agent — fase futura del proyecto):
1. CloudWatch → **"Log groups"**.
2. Busca `/nexshop/application`.

---

## 13. Cronograma del Proyecto

| Semana | Actividad | Entregable |
|--------|-----------|------------|
| 1 | Diseño de arquitectura + Template CF | `main-stack.yaml` |
| 2 | Despliegue de infraestructura + verificación | Stack en AWS |
| 3 | Desarrollo API Node.js (productos, usuarios) | `app/routes/` |
| 4 | Desarrollo Frontend HTML/CSS/jQuery | `app/public/` |
| 5 | Integración Frontend + Backend | App funcional |
| 6 | Testing + Monitoreo + Documentación | Docs completos |
| 7 | Presentación final | `.pptx` |

---

## 14. Solución de Problemas Comunes

### ❌ El stack falla con "CREATE_FAILED"

1. Ve a la pestaña **"Events"** del stack en CloudFormation.
2. Busca el evento con estado `CREATE_FAILED` (en rojo).
3. Lee el mensaje de error en la columna "Status reason".

**Errores más comunes:**
- `LabInstanceProfile not found` → El Sandbox no tiene ese perfil. Verifica que estás en un Sandbox de AWS Academy activo.
- `Invalid DB password` → La contraseña no cumple los requisitos. Debe tener mínimo 8 caracteres con letras y números.
- `Insufficient capacity` → El Sandbox no tiene capacidad para `t2.micro` en esa AZ. Intenta de nuevo en unos minutos.

### ❌ Las instancias están "unhealthy" en el Target Group

1. Conéctate a una instancia via SSM Session Manager.
2. Ejecuta:
   ```bash
   sudo cat /var/log/nexshop-userdata.log
   sudo pm2 status
   ```
3. Si PM2 no está corriendo, inicia manualmente:
   ```bash
   cd /opt/nexshop && sudo pm2 start app.js --name nexshop
   ```

### ❌ No puedo conectarme via SSM

El SSM Agent necesita que la instancia tenga acceso a internet (para contactar el endpoint de SSM). Verifica:
1. La instancia está en una subred que tiene ruta al NAT Gateway.
2. El `LabInstanceProfile` está asociado a la instancia.

### ❌ La aplicación no puede conectarse a RDS

1. Verifica que el Security Group de RDS permite tráfico desde el Security Group de la App.
2. Verifica el archivo `.env` en la instancia:
   ```bash
   sudo cat /opt/nexshop/.env
   ```
3. Asegúrate de que `DB_HOST` tiene el endpoint correcto de RDS.

---

## 📌 Comandos de Referencia Rápida

```bash
# Ver el estado del stack
aws cloudformation describe-stacks --stack-name nexshop-stack

# Ver los outputs del stack (para obtener la URL del ALB, endpoint RDS, etc.)
aws cloudformation describe-stacks --stack-name nexshop-stack \
  --query "Stacks[0].Outputs"

# Listar todas las instancias EC2
aws ec2 describe-instances --query \
  "Reservations[*].Instances[*].[InstanceId,State.Name,Tags[?Key=='Name'].Value|[0]]" \
  --output table

# Ver el estado del ASG
aws autoscaling describe-auto-scaling-groups \
  --auto-scaling-group-names nexshop-asg

# Conectarse a una instancia via SSM (reemplaza INSTANCE_ID)
aws ssm start-session --target INSTANCE_ID

# Eliminar el stack (cuando termines el proyecto)
aws cloudformation delete-stack --stack-name nexshop-stack
```

---

*Guía elaborada para el Proyecto Final de Infraestructura III — Universidad ICESI*  
*Docente: Ing. Mario German Castillo Ramirez*
