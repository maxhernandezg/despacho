# Microservicio Despacho — Despliegue Cloud-Native en AWS EKS

Microservicio **despacho** (Spring Boot) del sistema de gestión de despachos de
**Innovatech**, desplegado en un clúster **Kubernetes (AWS EKS)** con pipeline
**CI/CD** automatizado, una capa **serverless** (Lambda + SQS + API Gateway) y
una capa de **observabilidad** (Micrometer + Prometheus + Grafana en local,
CloudWatch Container Insights en el clúster).

---

## Equipo

| Integrante | Usuario de GitHub | Rol en el encargo |
|------------|-------------------|-------------------|
| Maximiliano Hernandez Gallardo | [@maxhernandezg](https://github.com/maxhernandezg) | Configuracion del repositorio, pipeline de CI/CD y revision de PRs |
| Marcos del Canto Vargas | [@MarcosdelCanto](https://github.com/MarcosdelCanto) | Documentacion de convenciones, pruebas y revision de PRs |

Ambos integrantes figuran como *code owners* del repositorio
(`.github/CODEOWNERS`), por lo que GitHub solicita automaticamente su
revision en cada Pull Request.

Asignatura **DOY0101 — Ingenieria DevOps** · Evaluacion Parcial N°2 y
Evaluacion Parcial N°3 · Repositorio: `maxhernandezg/msv-despacho`

La Evaluacion Parcial N°3 agrega sobre el mismo repositorio la capa de
observabilidad y las compuertas de cumplimiento del pipeline: ver
[📊 Observabilidad](#-observabilidad),
[🔭 Observabilidad en la nube](#-observabilidad-en-la-nube-eks--cloudwatch),
[✅ Cumplimiento y calidad](#-cumplimiento-y-calidad) y
[🧭 Decisiones técnicas sustentadas en los datos](#-decisiones-técnicas-sustentadas-en-los-datos).

---

## Estrategia de ramificacion

### Modelos evaluados

| Modelo | Como funciona | Donde rinde mejor | Limitaciones |
|--------|---------------|-------------------|--------------|
| **Git Flow** | Dos ramas permanentes (`main` y `develop`) y ramas temporales `feature/`, `release/` y `hotfix/`. | Equipos con versiones identificables y despliegues planificados; separa con claridad lo que esta en produccion de lo que esta en desarrollo. Permite corregir produccion (`hotfix/`) sin arrastrar trabajo a medio terminar. | Mas ramas que administrar; si las `feature/` viven mucho tiempo aparecen conflictos grandes al integrar. |
| **GitHub Flow** | Una sola rama permanente (`main`) y ramas cortas por cambio, integradas por Pull Request y desplegadas de inmediato. | Aplicaciones web y servicios en la nube con despliegue continuo varias veces al dia. | No distingue "listo para probar" de "listo para produccion": todo lo integrado esta publicado. Exige alta cobertura de pruebas automatizadas. |
| **Trunk-Based Development** | Todo el equipo integra al tronco (`main`) al menos una vez al dia, con ramas de muy corta vida y *feature flags* para lo inconcluso. | Equipos maduros con integracion continua estricta, despliegues automatizados y pruebas confiables. Minimiza el costo de integracion. | Requiere disciplina y automatizacion alta; sin ellas se rompe la rama principal con facilidad. |

### Modelo adoptado: Git Flow

Este repositorio implementa **Git Flow** con las ramas `main`, `develop`,
`feature/*` y `hotfix/*`. Los criterios de la decision fueron:

1. **Separacion entre produccion y desarrollo.** `main` refleja lo que esta
   corriendo en el cluster EKS: cada push a esa rama dispara el despliegue real
   (`deploy-eks.yml`). Contar con `develop` permite integrar y probar trabajo
   del equipo sin tocar el ambiente desplegado.
2. **Trabajo en paralelo de dos personas.** Cada integrante desarrolla en su
   propia rama `feature/` y la integracion ocurre en un punto unico y revisado
   (el Pull Request hacia `develop`), lo que evita pisar el trabajo del otro.
3. **Correcciones urgentes sin arrastrar cambios.** Una rama `hotfix/` nace de
   `main`, se corrige el defecto y vuelve a `main` y a `develop`, sin publicar
   funcionalidades a medio terminar que esten en `develop`.
4. **Trazabilidad exigida por el encargo.** Los merge commit (`--no-ff`) dejan
   en el historial el punto exacto de integracion de cada Pull Request, con su
   revision y el resultado del pipeline asociado.

Se descarto **trunk-based development** porque el equipo despliega sobre un
laboratorio AWS Academy cuyas credenciales son temporales y la cadencia de
integracion no es diaria; y **GitHub Flow** porque no ofrece una rama de
integracion previa a produccion, que es justamente la que permite acumular y
validar varios cambios antes de desplegar.

### Ramas del repositorio

| Rama | Proposito | Nace de | Se integra a | Automatizacion asociada |
|------|-----------|---------|--------------|-------------------------|
| `main` | Codigo en produccion (desplegado en EKS) | — | — | `CI` en cada push + `CD` (build, push a ECR, deploy a EKS) |
| `develop` | Integracion del trabajo del equipo | `main` | `main` | `CI` en cada push |
| `feature/pipeline-ci` | Pipeline de integracion continua | `develop` | `develop` | `CI` en el Pull Request |
| `feature/documentacion-git` | Convenciones y guia de buenas practicas | `develop` | `develop` | `CI` en el Pull Request |
| `hotfix/location-header-post` | Correccion urgente del encabezado `Location` | `main` | `main` y `develop` | `CI` en el PR + `CD` al integrar |

```
main       ──●──────────────────────────────●───────────────●──────► (produccion / EKS)
              \                            /↑              /↑
               \                          /  \            /  \
develop     ────●────●────●──────────────●─────\──────────●    \    (integracion)
                 ↑    ↑                          \             \
      feature/pipeline-ci  feature/documentacion-git    hotfix/location-header-post
```

### Convenciones de trabajo

El detalle completo (naming de ramas, mensajes de commit, estructura de
carpetas, control de versiones, flujo de merge y estrategia de revision) esta
en **[CONTRIBUTING.md](CONTRIBUTING.md)**. En resumen:

- **Ramas:** `feature/<nombre-corto>` y `hotfix/<nombre-corto>`, en minusculas
  y separadas por guion medio.
- **Commits:** Conventional Commits — `feat`, `fix`, `docs`, `test`, `ci`,
  `build`, `refactor`, `chore` — en imperativo y con un cambio logico por commit.
- **Merge:** solo por Pull Request, con merge commit (`--no-ff`), CI en verde y
  revision cruzada del otro integrante. Sin `push` directo a `main` ni `develop`.
- **Revision:** se verifica que el CI pase, que el cambio corresponda al titulo
  del PR, que se respeten las convenciones y que no se filtren credenciales ni
  artefactos generados.

La trazabilidad del flujo colaborativo (comandos ejecutados y Pull Requests
integrados) esta documentada en **[docs/bitacora-git.md](docs/bitacora-git.md)**.

---

## Automatizacion: rol de GitHub Actions en el CI/CD

El repositorio tiene dos workflows con responsabilidades separadas:

| Workflow | Archivo | Se dispara con | Que hace | Etapa |
|----------|---------|----------------|----------|-------|
| **CI - despacho** | `.github/workflows/ci.yml` | push a `main` y a `develop`, pull request a `main` y a `develop` | Compila con JDK 17, ejecuta las pruebas, analiza el codigo en SonarCloud, valida la construccion de la imagen Docker y levanta el stack completo en un entorno simulado | Integracion continua |
| **CD - despacho** | `.github/workflows/deploy-eks.yml` | push a `main` (merge de un PR) | Construye la imagen, la publica en Amazon ECR etiquetada con el SHA del commit y actualiza el Deployment en el cluster EKS | Entrega continua |

El push a `main` tambien dispara el CI: un merge directo o un `hotfix/` integrado
sin Pull Request igual queda compilado, probado y analizado antes de que el CD
lo lleve al cluster.

### Etapas del pipeline

| # | Job | Workflow | Depende de | Que ejecuta |
|---|-----|----------|------------|-------------|
| 1 | `build-test` | CI | — | JDK 17 Temurin con cache de Maven y `./mvnw -B verify`: compilacion, pruebas unitarias con **JUnit 5 y Mockito** y reporte de cobertura con **JaCoCo** (`jacoco-maven-plugin`, fase `verify`). Publica `target/surefire-reports/` como artefacto `reporte-pruebas-despacho` |
| 2 | `analisis-seguridad` | CI | `build-test` | Tres compuertas en orden dentro del mismo job: `bash scripts/auditoria.sh` (cumplimiento del repositorio), **Snyk** (`snyk/actions/maven@v1.0.0` con `--severity-threshold=high`) sobre las dependencias Maven y analisis estatico en **SonarCloud** (`sonar:sonar`) del proyecto `maxhernandezg_msv-despacho` con `-Dsonar.qualitygate.wait=true`, que espera el veredicto del **quality gate** y falla si no se cumple. Detalle en [✅ Cumplimiento y calidad](#-cumplimiento-y-calidad) |
| 3 | `docker-build` | CI | `build-test` + `analisis-seguridad` | `docker build` de la imagen etiquetada con el SHA del commit. Valida que el `Dockerfile` multi-stage construye; no publica la imagen |
| 4 | `despliegue-simulado` | CI | `docker-build` | Clona el repositorio hermano `msv_ventas`, genera el `.env` desde `.env.example` y levanta el stack con `docker compose up -d --build`. Verifica con `curl` que `venta` (8080) y `despacho` (8081) responden, publica el **tiempo de despliegue** en el resumen de la ejecucion (`$GITHUB_STEP_SUMMARY`), muestra `docker compose logs` si falla y apaga el stack con `docker compose down -v` |
| 5 | `build-push-deploy` | CD | CI en verde sobre `main` | Publica la imagen en Amazon ECR (`:<sha>` y `:latest`), aplica `k8s/despacho.yaml`, hace `kubectl set image` con el SHA y espera el `rollout status` |

El escaneo de dependencias corre fuera de los workflows: **Dependabot**
(`.github/dependabot.yml`) revisa semanalmente las dependencias Maven y las
versiones de las propias actions, y abre un Pull Request por cada actualizacion.
Las versiones mayores quedan excluidas porque rompen la compilacion (el salto de
`spring-boot` 3.4.4 a 4.x), de modo que cada PR de Dependabot entra al mismo CI
con posibilidades reales de quedar en verde.

**Cadena de dependencias.** Los jobs se ejecutan en serie mediante `needs`, no en
paralelo, y cada uno es condicion del siguiente:

```
build-test ──► analisis-seguridad ──► docker-build ──► despliegue-simulado
                                                              │
                                              merge a main ──► build-push-deploy (CD)
```

La consecuencia practica es que la calidad bloquea la entrega: si las pruebas
fallan no se ejecuta el analisis; si **cualquiera de las tres compuertas de
`analisis-seguridad` falla — auditoria, Snyk o el quality gate de SonarCloud —
no se construye la imagen**, no se levanta el entorno simulado y el Pull Request
queda en rojo, de modo que el cambio no se integra a `main` y el CD no recibe
nada que desplegar. No existe ninguna ruta que llegue a ECR o a EKS sin haber
pasado por la compilacion, las pruebas y el analisis de codigo.

**Rol en el proceso CI/CD.** El workflow de CI es la barrera de calidad: se
ejecuta en un runner efimero de GitHub (entorno limpio en la nube), por lo que
detecta errores que en la maquina de un integrante pasarian inadvertidos —
dependencias faltantes, configuracion que solo existe en local o pruebas que
dependen de una base de datos real. Al estar asociado al Pull Request, el
resultado del pipeline es parte de la revision: si el check esta rojo, el
cambio no se integra. El workflow de CD toma el codigo ya revisado e integrado
en `main` y lo lleva al cluster, cerrando el ciclo desde el commit hasta el
ambiente desplegado sin intervencion manual.

> El job de despliegue esta condicionado a la variable de repositorio
> `DEPLOY_EKS` (*Settings → Secrets and variables → Actions → Variables*).
> Con `DEPLOY_EKS=true` y las credenciales del Learner Lab vigentes
> (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`) el
> despliegue se ejecuta; en caso contrario se omite y el pipeline no falla.

### Trazabilidad y calidad

Cada cambio se puede seguir desde el commit hasta el pod en ejecucion:

| Mecanismo | Donde esta | Que garantiza |
|-----------|------------|---------------|
| **Imagen etiquetada con el SHA** | `deploy-eks.yml` publica `despacho:${{ github.sha }}` junto a `:latest` | El tag de la imagen que corre en el cluster identifica el commit exacto que la origino. `kubectl describe pod` responde que codigo esta desplegado, y volver atras es apuntar al SHA anterior |
| **Rollout controlado** | `kubectl set image` + `kubectl rollout status --timeout=180s` sobre un Deployment con `RollingUpdate` (`maxSurge: 0`, `maxUnavailable: 1`) | El despliegue reemplaza los pods de a uno y el job falla si el nuevo pod no pasa su `readinessProbe` dentro del tiempo limite, dejando el rollout detenido en vez de publicar una version rota |
| **Reporte de pruebas como artefacto** | `build-test` sube `target/surefire-reports/` con `if: always()` | El detalle de cada prueba queda descargable desde la ejecucion del workflow, tambien cuando el job fallo, que es justo cuando se necesita |
| **Quality gate bloqueante** | `analisis-seguridad` con `-Dsonar.qualitygate.wait=true` | El umbral de calidad y seguridad de SonarCloud es una condicion de la cadena, no un informe opcional: si no se cumple, el pipeline se corta |
| **Cobertura medida** | JaCoCo en la fase `verify`, reportada a SonarCloud | La cobertura se calcula en cada ejecucion y entra en el veredicto del quality gate |
| **Revision por Pull Request** | `.github/CODEOWNERS`, `PULL_REQUEST_TEMPLATE.md` y merge `--no-ff` | Ningun cambio entra a `develop` ni a `main` sin la revision del otro integrante y con el CI en verde. El merge commit deja en el historial el punto de integracion, su PR y el resultado del pipeline |

---

## Declaracion de uso de Inteligencia Artificial

Conforme a las indicaciones de la evaluacion y a la politica institucional
(<https://bibliotecas.duoc.cl/ia>), se declara:

- **Herramienta utilizada:** Claude (Anthropic), asistente de codigo.
- **Uso dado:** apoyo en la redaccion y formato de la documentacion tecnica
  (este README y `CONTRIBUTING.md`), configuracion de los archivos YAML de
  GitHub Actions y revision de la estructura del repositorio.
- **Validacion:** el equipo reviso, ejecuto y verifico todo el contenido
  generado: los workflows fueron ejecutados en GitHub Actions y las pruebas
  corridas localmente antes de integrarse.
- **Sin apoyo de IA:** la eleccion del modelo de ramificacion, las
  justificaciones tecnicas y las reflexiones individuales de la seccion
  siguiente son elaboracion propia del equipo.

## Conclusiones y reflexiones individuales

<!-- Esta seccion debe ser redactada por cada integrante SIN apoyo de IA,
     segun lo exige la pauta de la evaluacion. Incluir aprendizaje y
     contribucion personal al proyecto. -->

**Maximiliano Hernandez Gallardo:**
_(completar)_

**Marcos del Canto Vargas:**
_(completar)_

---

## 🏗️ Arquitectura

```
                          Internet
                             │
              ┌──────────────┴───────────────┐
              ▼                               ▼
   ┌────────────────────┐          ┌─────────────────────┐
   │  AWS Load Balancer │          │   API Gateway (HTTP) │
   │  (URL pública)     │          │   POST /despacho     │
   └─────────┬──────────┘          └──────────┬──────────┘
             ▼                                 ▼
   ┌────────────────────┐          ┌─────────────────────┐
   │  Front (nginx)     │          │ Lambda productor    │
   │  reverse proxy     │          └──────────┬──────────┘
   └─────────┬──────────┘                     ▼
             ▼                        ┌─────────────────┐
   ┌─────────────────────┐           │   Cola SQS      │
   │ venta-service       │           └────────┬────────┘
   │ despacho-service    │                    ▼
   │   (microservicios)  │           ┌─────────────────────┐
   └─────────┬───────────┘           │ Lambda consumidor   │
             ▼                        └─────────────────────┘
   ┌─────────────────────┐
   │ PostgreSQL (pod)    │
   └─────────────────────┘
       (todo en EKS)
```

- **Clúster:** AWS EKS (`innovatech-eks`), Kubernetes 1.35.
- **Microservicios:** `despacho` (8081) y `venta` (8080), Spring Boot.
- **Base de datos:** PostgreSQL 16 como pod dentro del clúster (puerto 5432,
  base `innovatech`), compartida por ambos microservicios y respaldada por un
  `PersistentVolumeClaim`.
- **Frontend:** React + nginx (reverse proxy a los microservicios).
- **Serverless:** ver [`serverless/README.md`](serverless/README.md).

---

## 🛠️ Tecnologías

| Capa | Tecnología |
|------|-----------|
| Lenguaje | Java 17 (Spring Boot) |
| Base de datos | PostgreSQL 16 (puerto 5432, base `innovatech`) |
| Pruebas | JUnit 5, Mockito, H2 en memoria |
| Contenedores | Docker (multi-stage) |
| Orquestación local | Docker Compose |
| Orquestación | Kubernetes — AWS EKS |
| Registro de imágenes | Amazon ECR |
| CI/CD | GitHub Actions |
| Calidad de código | SonarCloud (quality gate), JaCoCo |
| Seguridad de dependencias | Snyk (umbral `high`), Dependabot |
| Serverless | AWS Lambda, SQS, API Gateway |
| Métricas de la aplicación | Micrometer + Spring Boot Actuator (`/actuator/prometheus`) |
| Observabilidad local | Prometheus, Grafana, cAdvisor |
| Observabilidad en la nube | CloudWatch Container Insights (modo OTel), CloudWatch Logs |

---

## 📂 Estructura del repositorio

```
msv-despacho/
├── .github/
│   ├── workflows/
│   │   ├── ci.yml          # CI: build + pruebas + Sonar + imagen + stack simulado
│   │   └── deploy-eks.yml  # CD: build → push ECR → deploy EKS (push a main)
│   ├── ISSUE_TEMPLATE/     # Plantillas de issues
│   ├── PULL_REQUEST_TEMPLATE.md
│   ├── dependabot.yml      # Escaneo semanal de dependencias
│   └── CODEOWNERS          # Revisores automaticos de cada PR
├── docs/
│   └── bitacora-git.md     # Trazabilidad del flujo colaborativo
├── k8s/
│   ├── despacho.yaml       # Deployment + Service + HPA del microservicio
│   └── postgres.yaml       # Namespace + PVC + Deployment + Service de la base
├── observabilidad/         # Configuracion de la capa de metricas
│   ├── prometheus.yml      # Targets y scrape_interval de 15s
│   └── grafana/provisioning/
│       ├── datasources/    # Prometheus como datasource por defecto
│       └── dashboards/     # Dashboard "Microservicios Innovatech"
├── scripts/
│   └── auditoria.sh        # Compuerta de cumplimiento del repositorio (CI)
├── serverless/             # Capa serverless (Lambda + SQS + API Gateway)
│   ├── provision.sh        # IaC: provisiona todo (idempotente)
│   ├── teardown.sh         # Borra la capa serverless
│   ├── productor-despacho/
│   └── consumidor-despacho/
├── src/
│   ├── main/               # Código fuente Spring Boot
│   └── test/               # Pruebas automatizadas (H2 en memoria)
├── .dockerignore           # Excluye del contexto de build lo que no va en la imagen
├── .env.example            # Plantilla de variables (el .env real no se versiona)
├── .gitignore
├── CONTRIBUTING.md         # Guia de buenas practicas del repositorio
├── Dockerfile              # Imagen del microservicio (multi-stage, Maven + JRE)
├── docker-compose.yml      # Stack local: postgres + venta + despacho + observabilidad
├── mvnw / .mvn/            # Maven Wrapper (misma version de Maven para todos)
└── pom.xml                 # Dependencias Maven
```

---

## 🐳 Levantar el stack completo en local

`docker-compose.yml` levanta seis contenedores: la base **PostgreSQL 16**, el
microservicio `venta` (8080), el microservicio `despacho` (8081) y la capa de
observabilidad — **Prometheus** (9090), **Grafana** (3000) y **cAdvisor**
(8082), descrita en [📊 Observabilidad](#-observabilidad). Como el stack incluye
los dos microservicios, ambos repositorios deben estar clonados **como carpetas
hermanas**:

```
Ingenieria Devops/
├── msv-despacho/     # este repositorio
└── msv_ventas/       # https://github.com/maxhernandezg/msv_ventas.git
```

```bash
# 1. Clonar los dos repositorios uno al lado del otro
git clone https://github.com/maxhernandezg/msv-despacho.git
git clone https://github.com/maxhernandezg/msv_ventas.git

# 2. Crear el archivo de variables a partir de la plantilla
cd msv-despacho
cp .env.example .env

# 3. Construir las imagenes y levantar el stack
docker compose up --build
```

Los microservicios esperan a que el `healthcheck` de la base (`pg_isready`)
pase antes de arrancar, por lo que el primer `up` tarda algo mas.

```bash
docker compose ps        # estado de los seis contenedores
docker compose logs -f   # seguir los logs
docker compose down      # apagar (agregar -v para borrar tambien los datos)
```

Endpoints: `GET http://localhost:8081/api/v1/despachos` y
`GET http://localhost:8080/api/v1/ventas`.

> **`.env` no se versiona.** Esta en `.gitignore` y contiene las credenciales de
> la base y del Grafana local. Lo que se versiona es `.env.example`, con los
> valores de ejemplo para desarrollo local. Es el mismo archivo que el job
> `despliegue-simulado` del CI genera con `cp .env.example .env` antes de
> levantar el stack. `scripts/auditoria.sh` escanea tambien `.env.example` y
> solo tolera las dos contraseñas de ejemplo que el propio script declara en su
> lista de permitidos (la de PostgreSQL y la de Grafana, con los valores de la
> plantilla): cualquier otra credencial literal que se agregue ahi hace fallar
> el CI.

### Solo el microservicio despacho

```bash
docker build -t despacho:local .

docker run -p 8081:8081 \
  -e DB_ENDPOINT=<host-postgres> -e DB_PORT=5432 \
  -e DB_NAME=innovatech -e DB_USERNAME=postgres -e DB_PASSWORD=<pass> \
  despacho:local
```

La imagen corre como el usuario sin privilegios `spring` (UID 1001), no como
`root`.

---

## 📊 Observabilidad

La aplicación publica sus propias métricas, Prometheus las recolecta, Grafana
las grafica y cAdvisor agrega el consumo de CPU y memoria que la JVM no ve. Los
cuatro componentes forman parte del mismo `docker-compose.yml`, por lo que la
capa de observabilidad se levanta con el stack:

| Componente | Rol | Puerto | Donde se configura |
|------------|-----|--------|--------------------|
| **Micrometer + Spring Boot Actuator** | Instrumentan la aplicación y exponen las métricas en formato Prometheus en **`/actuator/prometheus`** | 8081 (`despacho`), 8080 (`venta`) | `micrometer-registry-prometheus` en `pom.xml` y las claves `management.*` de `src/main/resources/application.properties` |
| **Prometheus** | Hace *scrape* de los dos microservicios y de cAdvisor **cada 15 s** y guarda las series temporales | 9090 | `observabilidad/prometheus.yml` (`scrape_interval: 15s`) |
| **Grafana** | Muestra el dashboard **Microservicios Innovatech**, aprovisionado automáticamente al arrancar: ni el *datasource* ni el dashboard se importan a mano | 3000 | `observabilidad/grafana/provisioning/` |
| **cAdvisor** | Expone CPU y memoria **por contenedor**, que la JVM no reporta porque mide solo su propio proceso | 8082 | servicio `cadvisor` de `docker-compose.yml` |

El *datasource* y el dashboard se montan como volumen de solo lectura desde
`observabilidad/grafana/provisioning/`, de modo que un Grafana recién creado ya
trae el dashboard cargado.

### Cómo se levanta

```bash
cp .env.example .env
docker compose up -d --build
```

| URL | Qué entrega |
|-----|-------------|
| <http://localhost:8081/actuator/prometheus> | Métricas crudas de `despacho` en formato Prometheus |
| <http://localhost:8081/actuator/health> | Estado de la aplicación y de sus grupos `readiness` y `liveness` |
| <http://localhost:9090/targets> | Estado de cada *target*: confirma que Prometheus alcanza los tres endpoints |
| <http://localhost:3000> | Grafana; el dashboard está en *Dashboards → Microservicios Innovatech* |
| <http://localhost:8082> | Interfaz de cAdvisor |

Las credenciales de Grafana salen de `GRAFANA_USER` y `GRAFANA_PASSWORD` del
`.env` (`admin` / `admin` en la plantilla, para uso local únicamente).

### Métricas clave

| Métrica | Consulta o fuente | Para qué sirve |
|---------|-------------------|----------------|
| **Disponibilidad** | `up{job=~"venta\|despacho"}` | Vale 1 si Prometheus alcanzó el endpoint en el último *scrape* y 0 si no. Es la señal de caída del servicio, independiente de lo que la propia aplicación informe |
| **Peticiones por segundo** | `sum by (application) (rate(http_server_requests_seconds_count[1m]))` | Carga real que recibe cada microservicio. Es la base para dimensionar réplicas y para saber si una caída de errores viene de una corrección o de que dejó de llegar tráfico |
| **Errores 5xx por segundo** | `sum by (application) (rate(http_server_requests_seconds_count{status=~"5.."}[1m]))` | Fallos atribuibles al servidor. Separa "la aplicación responde" de "la aplicación responde bien": el proceso puede estar vivo y devolver 500 en todas las peticiones |
| **Latencia p95** | `histogram_quantile(0.95, sum by (le, application) (rate(http_server_requests_seconds_bucket[5m])))` | Tiempo que no supera el 95% de las peticiones. Requiere el histograma habilitado con `management.metrics.distribution.percentiles-histogram.http.server.requests=true`; el promedio esconde justamente la cola lenta que afecta al usuario |
| **CPU por contenedor** | `sum by (name) (rate(container_cpu_usage_seconds_total{name=~"venta\|despacho\|postgres"}[1m]))` | Núcleos consumidos por contenedor, comparables con los `requests` y `limits` de CPU del Deployment |
| **Memoria por contenedor** | `container_memory_usage_bytes{name=~"venta\|despacho\|postgres"}` | Bytes que el contenedor tiene ocupados. Es la cifra que el kubelet compara con `limits.memory` antes de un OOM kill |
| **Memoria JVM usada** | `sum by (application) (jvm_memory_used_bytes{area="heap"})` | *Heap* ocupado por la aplicación. Junto a la memoria del contenedor distingue una fuga en el código de la presión del contenedor por otras causas (metaspace, buffers nativos) |
| **Tiempo de despliegue** | Job `despliegue-simulado` del CI: se publica en el resumen de la ejecución (`$GITHUB_STEP_SUMMARY`) | Segundos entre el `docker compose up -d --build` y el primer `200` simultáneo de `venta` y `despacho`. Mide cuánto tarda el sistema en quedar operativo tras un cambio. Si la marca de inicio no llega al paso de verificación, el resumen lo declara en vez de publicar un número inventado |
| **Cobertura de pruebas** | JaCoCo (`jacoco-maven-plugin`, fase `verify`), reportada a SonarCloud | Proporción del código ejercitada por las pruebas. Entra en el veredicto del quality gate, por lo que un cambio sin pruebas puede cortar el pipeline |

---

## ☁️ Despliegue en el clúster EKS

### Requisitos
- `aws` CLI con credenciales del AWS Academy Learner Lab
- `kubectl` configurado:
  ```bash
  aws eks update-kubeconfig --region us-east-1 --name innovatech-eks
  ```

### Crear el Secret de la base (una sola vez)

La contraseña de PostgreSQL **no está en ningún manifiesto**: tanto
`k8s/postgres.yaml` como `k8s/despacho.yaml` la leen del Secret
`db-credentials`, que hay que crear a mano antes del primer `apply`:

```bash
# El namespace también lo declara k8s/postgres.yaml; crearlo aquí es idempotente
kubectl create namespace innovatech

kubectl create secret generic db-credentials \
  --from-literal=password=<clave> -n innovatech
```

Si se aplican los manifiestos antes de crear el Secret, los pods quedan en
`CreateContainerConfigError` hasta que exista; al crearlo, el kubelet reintenta
y arrancan solos.

### Desplegar

```bash
# Base de datos: Namespace innovatech + PVC + Deployment + Service "postgres"
kubectl apply -f k8s/postgres.yaml
kubectl rollout status deployment/postgres -n innovatech

# Microservicio: Deployment + Service + HPA
kubectl apply -f k8s/despacho.yaml
kubectl rollout status deployment/despacho -n innovatech
```

`k8s/postgres.yaml` contiene, en un solo archivo, el `Namespace` `innovatech`,
el `PersistentVolumeClaim` de 5 Gi que conserva los datos entre reinicios del
pod, el `Deployment` de `postgres:16` con su `readinessProbe` (`pg_isready`) y
el `Service` ClusterIP. El Service se llama exactamente **`postgres`** porque es
el valor que los Deployment de `venta` y `despacho` ya traen en su variable
`DB_ENDPOINT`: la resolución es por DNS interno del clúster (CoreDNS).

El microservicio queda como `despacho-service:8081` (ClusterIP), consumido por
el frontend vía DNS interno del clúster (CoreDNS).

---

## 🧩 Sobre el clúster (escalabilidad y disponibilidad)

EKS separa el clúster en dos planos (equivalente a manager/worker):

| Rol | En EKS | Función |
|-----|--------|---------|
| **Manager** | Plano de control (gestionado por AWS) | API server, scheduler, etcd |
| **Worker** | Node group (2× EC2 `t3.medium`) | Ejecutan los pods |

- **Alta disponibilidad:** 2 nodos en 2 zonas de disponibilidad distintas; si un
  nodo/pod cae, Kubernetes lo reprograma automáticamente (self-healing).
- **Escalar nodos (workers):**
  ```bash
  aws eks update-nodegroup-config --cluster-name innovatech-eks \
    --nodegroup-name innovatech-nodes \
    --scaling-config minSize=2,maxSize=4,desiredSize=3
  ```
- **Escalar pods (manual):**
  ```bash
  kubectl scale deployment/despacho --replicas=3 -n innovatech
  ```
- **Escalar pods (automático):** un **HPA** ajusta las réplicas según CPU (ver abajo).

---

## 📈 Autoscaling (HPA)

El `HorizontalPodAutoscaler` escala el microservicio entre 2 y 3 réplicas cuando
el CPU promedio supera el **50%** (`minReplicas: 2` para mantener una réplica
viva por zona de disponibilidad):

```bash
kubectl get hpa -n innovatech          # ver estado del autoscaling
kubectl top pods -n innovatech         # ver consumo de CPU/memoria
```

---

## 🔭 Observabilidad en la nube (EKS + CloudWatch)

El clúster **`innovatech-eks`**, en la región **`us-east-1`**, envía su
telemetría a Amazon CloudWatch.

### Container Insights en modo OTel

El complemento de observabilidad de CloudWatch despliega en el clúster un
*collector* de **OpenTelemetry** que recolecta métricas de nodos, pods y
contenedores y las envía a CloudWatch. La aplicación no cambia: es la misma
clase de información que cAdvisor entrega en el stack local (CPU, memoria,
reinicios de contenedor), pero tomada del clúster real y correlacionada con los
objetos de Kubernetes.

### Registros del plano de control

Los **cinco tipos de registro** que EKS puede emitir están habilitados y llegan
al grupo de CloudWatch Logs `/aws/eks/innovatech-eks/cluster`:

| Registro | Qué queda registrado |
|----------|----------------------|
| `api` | Peticiones recibidas por el API server del clúster |
| `audit` | Qué identidad ejecutó qué acción sobre qué recurso |
| `authenticator` | Autenticación de IAM contra el clúster |
| `controllerManager` | Decisiones de los controladores: réplicas, endpoints, reconciliación |
| `scheduler` | Asignación de pods a nodos, y el motivo cuando un pod queda `Pending` |

El plano de control es gestionado por AWS y no admite `kubectl logs`, por lo que
estos registros son la única vía para reconstruir, por ejemplo, por qué el
`topologySpreadConstraints` del Deployment dejó un pod sin programar.

### Sondas de salud del Deployment

Las sondas de `k8s/despacho.yaml` consultan los grupos de salud de Actuator en
lugar de abrir un socket TCP, habilitados con
`management.endpoint.health.probes.enabled=true`:

| Sonda | Ruta | `initialDelaySeconds` | `periodSeconds` |
|-------|------|----------------------|-----------------|
| `readinessProbe` | `/actuator/health/readiness` | 40 | 10 |
| `livenessProbe` | `/actuator/health/liveness` | 90 | 20 |

La diferencia práctica es que un puerto abierto ya no basta para que el pod
entre al Service: Tomcat acepta conexiones antes de que el contexto de Spring
termine de inicializarse, y con `tcpSocket` el tráfico llegaba a un pod que
todavía no podía atenderlo.

### Limitación encontrada

El **mapa de servicios** de Container Insights no se pudo habilitar. Depende de
**Network Flow Monitor**, y el entorno **AWS Academy Learner Lab** no autoriza
ese servicio: la operación falla por permisos sobre
`networkflowmonitor:ListMonitors`, que la política del laboratorio no concede y
que la cuenta del alumno no puede ampliar. Las métricas de nodos, pods y
contenedores y los registros del plano de control sí quedan disponibles; lo que
falta es el grafo de dependencias entre servicios.

---

## ✅ Cumplimiento y calidad

El job `analisis-seguridad` del CI ejecuta **tres compuertas en orden** dentro
del mismo job. Los pasos de un job de GitHub Actions corren en secuencia y el
job se detiene en el primero que falla, por lo que el orden define qué alcanza a
ejecutarse:

| # | Compuerta | Qué revisa | Qué pasa si falla |
|---|-----------|------------|-------------------|
| 1 | `bash scripts/auditoria.sh` | Verificaciones de cumplimiento del propio repositorio: que el `Dockerfile` corra con un usuario distinto de `root`; que no haya credenciales en claro en archivos versionados (incluido `.env.example`, del que solo se toleran los valores de ejemplo declarados en el script); que el quality gate de SonarCloud esté en modo bloqueante en `ci.yml`; que Snyk corra con `--severity-threshold=high`; que exista `.github/dependabot.yml`; y que JaCoCo esté declarado en `pom.xml` | Imprime cada verificación con `OK` o `FALLA`, el total de verificaciones ejecutadas y el número de fallas, y sale con código 1. Snyk y SonarCloud no se ejecutan |
| 2 | `snyk/actions/maven@v1.0.0` con `--severity-threshold=high` | Vulnerabilidades conocidas en el árbol de dependencias Maven. La acción está fijada a un tag de release, no a `@master`, para que el código que corre en el pipeline no cambie sin que el repositorio lo registre | El paso falla y SonarCloud no se ejecuta. Solo cortan el pipeline las vulnerabilidades de severidad alta o crítica: las menores quedan como información |
| 3 | `./mvnw -B verify sonar:sonar -Dsonar.qualitygate.wait=true` | Análisis estático en SonarCloud del proyecto `maxhernandezg_msv-despacho`, con la cobertura de JaCoCo generada en la misma fase `verify` | `qualitygate.wait=true` deja el job esperando el veredicto de SonarCloud y lo hace fallar si no se cumple: el umbral de calidad es una condición del pipeline, no un informe que se pueda ignorar |

**Efecto sobre la entrega.** `docker-build` declara
`needs: [build-test, analisis-seguridad]` y `despliegue-simulado` declara
`needs: docker-build`. Si cualquiera de las tres compuertas falla, el job queda
en rojo y los dos jobs siguientes no se ejecutan: **no se construye la imagen y
no se levanta el entorno simulado**. Al estar el check asociado al Pull Request,
el cambio tampoco se integra a `main`, que es la rama que dispara el CD.

**Dependabot.** Fuera de los workflows, `.github/dependabot.yml` revisa
**semanalmente** las dependencias Maven y las versiones de las propias actions,
y abre un Pull Request por cada actualización. Las **versiones mayores quedan
excluidas** (`update-types: ["version-update:semver-major"]` en `ignore`), de
modo que cada PR automático entra al mismo CI con posibilidades reales de quedar
en verde en lugar de llegar roto por un cambio incompatible.

---

## 🧭 Decisiones técnicas sustentadas en los datos

Las métricas y las compuertas no son solo evidencia: son los datos con los que
se ajusta la configuración del sistema. Cada decisión de abajo se toma
comparando una métrica concreta con un valor que está escrito en este
repositorio.

- **Dimensionar `requests` y `limits` del Deployment.**
  `container_memory_usage_bytes{name="despacho"}` se compara con los valores de
  `k8s/despacho.yaml`: `requests.memory: 512Mi` y `limits.memory: 1Gi`. Si el
  consumo en régimen estable se mantiene muy por debajo del *request*, bajarlo
  permite que el *scheduler* acomode más pods en los dos nodos `t3.medium`; si
  se acerca al límite de 1 Gi, hay que subirlo antes de que el kubelet mate el
  contenedor por OOM. El mismo razonamiento aplica a
  `container_cpu_usage_seconds_total` frente a `requests.cpu: 250m` y
  `limits.cpu: 1000m`.
- **Decidir si subir réplicas en el HPA.** El `HorizontalPodAutoscaler` escala
  por CPU al 50% entre 2 y 3 réplicas. Si la **latencia p95** sube mientras la
  CPU se mantiene bajo el 50%, el cuello de botella no es CPU y agregar réplicas
  no lo resuelve: el dato apunta a la base de datos o al pool de conexiones. Si
  p95 sube junto con la CPU y el HPA ya está en `maxReplicas: 3`, el límite es
  el techo del propio HPA y corresponde subirlo, teniendo en cuenta que
  `topologySpreadConstraints` con `maxSkew: 1` y `whenUnsatisfiable:
  DoNotSchedule` exige capacidad en las dos zonas de disponibilidad.
- **Decidir un rollback.** Un salto sostenido en la **tasa de 5xx** justo
  después de un rollout es la señal para volver atrás. La imagen se publica
  etiquetada con el SHA del commit (`deploy-eks.yml`), así que el rollback es
  apuntar al SHA anterior con `kubectl set image` o deshacer el rollout con
  `kubectl rollout undo`, sin esperar a reproducir el error en local. La
  **disponibilidad** (`up`) distingue el caso contrario: si el `up` cae a 0, el
  problema no es el código que responde mal sino el pod que no responde, y la
  revisión parte por los eventos del Deployment y la `readinessProbe`.
- **Decidir sobre el propio pipeline.** El **tiempo de despliegue** que el job
  `despliegue-simulado` publica en el resumen muestra cuánto tarda el stack en
  quedar operativo; es la cifra contra la que se evalúa si vale la pena ajustar
  los `initialDelaySeconds` de las sondas (40 s y 90 s), que hoy son la mayor
  espera del arranque. La **cobertura de JaCoCo** que SonarCloud evalúa indica
  dónde escribir las próximas pruebas: las clases con cobertura baja son las que
  harán fallar el quality gate en el siguiente cambio que las toque.

---

## ⚡ Capa serverless

Cola SQS + Lambdas (productor/consumidor) + API Gateway.
Ver instrucciones completas en **[`serverless/README.md`](serverless/README.md)**.

```bash
cd serverless && ./provision.sh    # provisiona todo (IaC)
```

---

## 💰 Bajar costos

```bash
cd serverless && ./teardown.sh     # borra la capa serverless
# Para borrar el clúster EKS: ver el repo del frontend / runbook
```
Demo CI/CD Sat Jun 27 09:53:44 -04 2026
