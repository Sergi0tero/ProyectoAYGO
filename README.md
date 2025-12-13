# 🔍 TF-Inspector

**Sistema Automatizado de Análisis de Infraestructura como Código con Inteligencia Artificial**

TF-Inspector es un sistema inteligente para analizar código Terraform que combina análisis impulsado por IA con inspección estática de código para identificar vulnerabilidades de seguridad, violaciones de buenas prácticas y problemas arquitectónicos en configuraciones de infraestructura cloud.

---


## 🏗️ Arquitectura

<img width="1441" height="951" alt="image" src="https://github.com/user-attachments/assets/9041d25e-b63e-46ee-9945-faae15f125e4" />


### Componentes de la Arquitectura

- **Frontend**: HTML/CSS/JS estático servido localmente
- **API Gateway**: API HTTP con soporte CORS
- **Lambda Function**: Capa de orquestación ligera
- **EC2 + Docker**: Inferencia del modelo de IA con API Flask
  - **Flask**: API REST para análisis
  - **Hugging Face**: Modelo DistilGPT2 para análisis de código
- **CloudWatch**: Monitoreo y logs centralizados
- **Diseño sin estado**: Sin base de datos, completamente efímero

---

## 🛠️ Tecnologías

### Frontend
- HTML5 / CSS3
- JavaScript Vanilla (ES6+)
- Diseño responsive

### Backend - Lambda
- Python 3.11
- AWS Lambda
- API Gateway (HTTP API)

### Backend - Servicio IA
- Python 3.11
- Flask 3.0.0
- Transformers 4.36.0 (Hugging Face)
- PyTorch 2.0+
- Modelo DistilGPT2

### Infraestructura
- AWS Lambda
- AWS API Gateway
- AWS EC2 (t2.small recomendado)
- AWS CloudWatch
- Docker / Docker Hub

---

## 📋 Requisitos Previos

- **Cuenta AWS** (Compatible con Free Tier o AWS Academy)
- **Docker** y cuenta de Docker Hub
- **Python 3.11+** (para desarrollo local)
- **Node.js** (para pruebas de estrés con Artillery - opcional)
- **Git**

---

## 🚀 Instalación

### 1. Clonar el Repositorio

```bash
git clone [https://github.com/tu-usuario/tf-inspector.git](https://github.com/Sergi0tero/ProyectoAYGO.git)
cd tf-inspector
```

### 2. Construir Imagen Docker

```bash
cd backend/api
docker build -t seanot26/tf-inspector-api:latest .
docker push seanot26/tf-inspector-api:latest
```

### 3. Desplegar Instancia EC2

**Crear EC2:**
- Tipo de instancia: `t3.large` 
- Security Group: Permitir puerto 8000 desde Lambda (o 0.0.0.0/0 para pruebas)
- Almacenamiento: 16 GB mínimo


**Instalar Docker y ejecutar contenedor:**
```bash
# Instalar Docker
sudo yum update -y
sudo yum install docker -y
sudo service docker start
sudo usermod -a -G docker ec2-user

# Cerrar sesión y volver a conectar, luego:
docker pull seanot26/tf-inspector-api:latest
docker run -d --name tf-inspector -p 8000:8000 --restart unless-stopped \
  seanot26/tf-inspector-api:latest

# Verificar que está corriendo
docker logs -f tf-inspector
```

### 4. Desplegar Función Lambda

**Crear Lambda:**
- Runtime: Python 3.11
- Memoria: 512 MB
- Timeout: 60 segundos
- Rol: Usar AWS Academy LabRole o crear rol personalizado

**Subir código:**
```bash
cd backend/lambda
zip lambda_deployment.zip lambda_function.py
# Subir mediante la Consola de AWS
```

**Agregar variable de entorno:**
- Clave: `EC2_API_URL`
- Valor: `http:/IP-PUBLICA-EC2:8000/analyze`
La IP publica de la EC2 cambia siempre que se reinicie el laboratorio

### 5. Crear API Gateway

- Tipo: HTTP API
- Integración: Función Lambda
- Ruta: `POST /analyze`
- Stage: `prod`
- Habilitar CORS

### 6. Actualizar Frontend

Editar `frontend/index.html`:
```javascript
const API_ENDPOINT = '[https://TU-URL-API-GATEWAY/prod/analyze](https://6ltlvpyw8g.execute-api.us-east-1.amazonaws.com/prod/analyze)';
```

### 7. Ejecutar Frontend usando live server
---

## 💻 Uso

### Interfaz Web

1. Abrir la interfaz web en el navegador
2. Pegar código Terraform o usar botones de ejemplo
3. Hacer clic en "Analizar Arquitectura"
4. Esperar 5-15 segundos para los resultados
5. Revisar el análisis:
   - Puntuación general (0-100)
   - Problemas de seguridad
   - Violaciones de buenas prácticas
   - Recomendaciones

## 📡 Documentación de la API

### POST /analyze

Analiza código Terraform y devuelve evaluación de seguridad.

**Endpoint:**
```
POST http://IP-EC2:8000/analyze
```

**Request:**
```json
{
  "code": "resource \"aws_s3_bucket\" \"ejemplo\" { ... }"
}
```

**Response:**
```json
{
  "overall_score": 75,
  "security_score": 80,
  "security_issues": [
    "🤖 AI detected: Potential hardcoded credentials",
    "🔴 CRITICAL: Unrestricted access (0.0.0.0/0)"
  ],
  "best_practices_score": 70,
  "violations": [
    "🤖 AI detected: No high availability configuration",
    "Missing resource tags"
  ],
  "recommendations": [
    "🤖 AI recommends: Enable encryption at rest",
    "🔒 Use AWS Secrets Manager",
    "📋 Implement tagging strategy"
  ]
}
```

### GET /health

Endpoint de verificación de salud.

**Response:**
```json
{
  "status": "healthy",
  "ai_enabled": true
}
```

---

## 🚀 Comandos Útiles

### Docker (EC2)

```bash
# Ver contenedores corriendo
docker ps

# Ver logs en tiempo real
docker logs -f tf-inspector

# Reiniciar contenedor
docker restart tf-inspector

# Detener contenedor
docker stop tf-inspector

# Ver uso de recursos
docker stats tf-inspector
```

### Lambda

```bash
# Empaquetar código
cd backend/lambda
zip lambda_deployment.zip lambda_function.py

# Ver logs (desde AWS CLI)
aws logs tail /aws/lambda/tf-inspector-analyzer --follow
```

---

## 🔐 Consideraciones de Seguridad

- **No almacena datos**: Todo el procesamiento es efímero
- **HTTPS obligatorio**: Todas las comunicaciones cifradas
- **IAM**: Control de acceso de mínimo privilegio
- **Sin credenciales**: Usa autenticación gestionada por AWS
- **Logs**: CloudWatch registra todas las operaciones
- **Network**: EC2 en subnet pública (puede mejorarse con VPC privada)
