# Microservicio Despacho — Despliegue Cloud-Native en AWS EKS

Microservicio **despacho** (Spring Boot) del sistema de gestión de despachos de
**Innovatech**, desplegado en un clúster **Kubernetes (AWS EKS)** con pipeline
**CI/CD** automatizado, una capa **serverless** (Lambda + SQS + API Gateway) y
una capa de **observabilidad** (Micrometer + Prometheus + Grafana en local,
CloudWatch Logs y los agentes de Container Insights en el clúster, con las
restricciones de permisos descritas en
[🚧 Limitaciones del entorno del laboratorio](#-limitaciones-del-entorno-del-laboratorio)).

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
[🚧 Limitaciones del entorno del laboratorio](#-limitaciones-del-entorno-del-laboratorio),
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
| 2 | `analisis-seguridad` | CI | `build-test` | Tres compuertas en orden dentro del mismo job: `bash scripts/auditoria.sh` (cumplimiento del repositorio), **Snyk** (`snyk test --severity-threshold=high`) sobre las dependencias Maven y analisis estatico en **SonarCloud** (`sonar:sonar`) del proyecto `maxhernandezg_msv-despacho` con `-Dsonar.qualitygate.wait=true`, que espera el veredicto del **quality gate** y falla si no se cumple. Detalle en [✅ Cumplimiento y calidad](#-cumplimiento-y-calidad) |
| 3 | `docker-build` | CI | `build-test` + `analisis-seguridad` | `docker build` de la imagen etiquetada con el SHA del commit. Valida que el `Dockerfile` multi-stage construye; no publica la imagen |
| 4 | `despliegue-simulado` | CI | `docker-build` | Clona el repositorio hermano `msv_ventas`, genera el `.env` desde `.env.example` y levanta el stack con `docker compose up -d --build`. Verifica con `curl` que `venta` (8080) y `despacho` (8081) responden, publica el **tiempo de despliegue** en el resumen de la ejecucion (`$GITHUB_STEP_SUMMARY`), muestra `docker compose logs` si falla y apaga el stack con `docker compose down -v` |
| 5 | `build-push-deploy` | CD | CI en verde sobre `main` | Valida que el secreto `DB_PASSWORD` no este vacio y corta el despliegue si lo esta; publica la imagen en Amazon ECR (`:<sha>` y `:latest`); aplica `k8s/postgres.yaml` (Namespace, StorageClass `gp3`, base y Service); crea o actualiza el Secret `db-credentials`; anota el Deployment de la base con el hash de la contrasena para que el cambio de clave propague; aplica `k8s/despacho.yaml`, hace `kubectl set image` con el SHA y espera el `rollout status` con `--timeout=600s`. El detalle de por que cada paso esta ahi: [🧭 Decisiones tecnicas](#-decisiones-técnicas-sustentadas-en-los-datos) |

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
| **Rollout controlado** | `kubectl set image` + `kubectl rollout status --timeout=600s` sobre un Deployment con `RollingUpdate` (`maxSurge: 0`, `maxUnavailable: 1`) | El despliegue reemplaza los pods de a uno y el job falla si el nuevo pod no pasa su `readinessProbe` dentro del tiempo limite, dejando el rollout detenido en vez de publicar una version rota. El limite subio de 180 s a 600 s por los contenedores init que inyecta el complemento de observabilidad: ver [🧭 Decisiones tecnicas](#-decisiones-técnicas-sustentadas-en-los-datos) |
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
  GitHub Actions y de los manifiestos de Kubernetes (`k8s/`), configuracion de
  la capa de observabilidad (stack local y agentes de CloudWatch en el cluster)
  y revision de la estructura del repositorio.
- **Uso dado en esta etapa:** configuracion del logging estructurado y de su
  centralizacion en Loki, analisis del informe de vulnerabilidades de Snyk y de
  las actualizaciones de dependencias aplicadas, evaluacion de la migracion a
  Spring Boot 4 registrada en la rama `intento-sb4`, el umbral de cobertura de
  JaCoCo y las verificaciones agregadas al script de auditoria.
- **Validacion:** el equipo reviso, ejecuto y verifico todo el contenido
  generado: los workflows fueron ejecutados en GitHub Actions, las pruebas
  corridas localmente y los manifiestos aplicados sobre el cluster EKS. Los
  mensajes de error, los eventos del planificador y el estado de los pods que
  cita este README fueron tomados de esas ejecuciones, no de una descripcion
  generada.
- **Alcance del apoyo en la documentacion:** la primera redaccion de varias
  secciones de este README, incluidas las que explican decisiones tecnicas, se
  elaboro con apoyo de la herramienta a partir de los hechos observados en las
  ejecuciones. El equipo reviso cada una, verifico que correspondiera a lo que
  efectivamente hizo y la reescribio donde no reflejaba su propio razonamiento.
  Las decisiones en si fueron tomadas por el equipo: que dependencias
  actualizar, no integrar la migracion a Spring Boot 4, dejar la compuerta de
  seguridad en rojo en lugar de silenciar los hallazgos, y documentar las
  limitaciones del entorno en vez de simular un resultado.
- **Sin apoyo de IA:** las conclusiones y las reflexiones individuales de la
  seccion siguiente fueron redactadas integramente por cada integrante, sin
  intervencion de la herramienta en su contenido ni en su redaccion.

## Conclusiones y reflexiones individuales

<!-- Esta seccion debe ser redactada por cada integrante SIN apoyo de IA,
     segun lo exige la pauta de la evaluacion. Incluir aprendizaje y
     contribucion personal al proyecto. -->

**Maximiliano Hernandez Gallardo:**
Durante el desarrollo de esta evaluación pude comprender de manera práctica la
importancia de la observabilidad dentro de una arquitectura basada en
microservicios. La implementación de métricas, registros centralizados y
paneles de monitoreo permitió obtener información objetiva sobre el
comportamiento de las aplicaciones y tomar decisiones fundamentadas. Además,
la experiencia de trabajar con EKS, GitHub Actions y herramientas de seguridad
reforzó mi comprensión del enfoque DevOps, donde la automatización, la calidad
y la seguridad deben estar presentes durante todo el ciclo de vida del
software.

**Marcos del Canto Vargas:**
La experiencia permitió comprobar que un pipeline de integración y despliegue
continuo no solo sirve para automatizar tareas, sino también para proteger la
calidad del producto mediante compuertas de seguridad y validaciones
automáticas. Uno de los aprendizajes más relevantes fue observar cómo los
hallazgos detectados por Snyk influyeron directamente en las decisiones
técnicas tomadas por el equipo. Asimismo, comprender las limitaciones reales
de un entorno cloud administrado ayudó a distinguir entre problemas de
infraestructura y aspectos propios del desarrollo de software, fortaleciendo
la capacidad de análisis y resolución de problemas.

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

- **Clúster:** AWS EKS (`innovatech-eks`), Kubernetes 1.37, 3 nodos
  `t3.medium` repartidos en tres zonas de disponibilidad.
- **Microservicios:** `despacho` (8081) y `venta` (8080), Spring Boot.
- **Base de datos:** PostgreSQL 16 como pod dentro del clúster (puerto 5432,
  base `innovatech`), compartida por ambos microservicios. En este entorno corre
  con almacenamiento efímero (`emptyDir`): el `PersistentVolumeClaim` no llega a
  aprovisionarse porque el laboratorio no permite dar permisos al controlador
  EBS CSI (ver
  [🚧 Limitaciones del entorno del laboratorio](#-limitaciones-del-entorno-del-laboratorio)).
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
| Observabilidad en la nube | CloudWatch Logs (plano de control), agentes de Container Insights en modo OTel |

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
│   └── postgres.yaml       # Namespace + StorageClass gp3 + PVC + Deployment + Service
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

> **Los dos paneles de cAdvisor quedan vacíos sobre Docker Desktop en Windows.**
> El contenedor arranca y expone unas 1.700 series, pero todas quedan
> identificadas solo por `id="/docker/<hash>"`, sin la etiqueta `name` que usan
> las consultas. Su propio log da la causa: no encuentra
> `/rootfs/var/lib/docker/image/overlayfs/layerdb/mounts/<hash>/mount-id`,
> porque Docker Desktop usa el controlador `overlayfs`, que no mantiene el
> árbol `layerdb` del que cAdvisor lee los metadatos para resolver el nombre del
> contenedor. Los montajes del `docker-compose.yml` son los estándar: sobre un
> host Linux con `overlay2` —el runner de GitHub Actions y los nodos del
> clúster— los paneles se llenan sin cambios. No se reescribió la consulta para
> usar el `id` porque etiquetar los paneles con el hash en lugar del nombre los
> vuelve ilegibles. Las métricas de la JVM y de las peticiones HTTP no dependen
> de cAdvisor: vienen de Micrometer dentro de cada servicio.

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

Las métricas **no se eligieron por venir habilitadas por defecto**, sino
aplicando dos métodos complementarios que cubren las dos caras del sistema:

- **RED** — para los *servicios*, mira el trabajo desde fuera: **R**ate
  (peticiones por segundo), **E**rrors (5xx por segundo) y **D**uration
  (latencia p95). Son las tres primeras filas de la tabla y responden a *¿se
  está atendiendo bien al usuario?*
- **USE** — para los *recursos*, mira el agotamiento desde dentro:
  **U**tilization (CPU por contenedor), **S**aturation (memoria del contenedor y
  heap de la JVM) y **E**rrors. Responden a *¿por qué se degrada antes de
  caerse?*

La disponibilidad (`up`) actúa como señal de corte: si vale 0, el resto de las
métricas no significa nada porque no hay nadie respondiendo. Entre ambos métodos
quedan cubiertas las **cuatro señales doradas** de Google SRE —latencia,
tráfico, errores y saturación— y el pilar de **logs** lo cubre la sección
anterior.

**Objetivos de servicio.** Sobre esas métricas se fijan los **SLI** y el **SLO**
asociado, que es lo que convierte un gráfico en una decisión:

| SLI | SLO propuesto | Consecuencia si se incumple |
|-----|---------------|------------------------------|
| Disponibilidad (`up`) | 99% mensual | Revisar sondas y recursos del Deployment |
| Peticiones sin error 5xx | 99,5% semanal | Revertir el último despliegue |
| Latencia p95 | < 500 ms | Revisar consultas y tamaño del pool de conexiones |

El **MTTR** —tiempo medio hasta restablecer el servicio— es lo que justifica el
gasto en observabilidad: el tablero y los logs centralizados existen para
acortar la parte del incidente que se va en *entender qué pasa*, que suele ser
la más larga.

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

### 📝 Logs

Las métricas avisan de que algo va mal; los logs explican **por qué**. El
servicio emite sus registros en formato **ECS** mediante el soporte de logging
estructurado que Spring Boot trae de serie, sin dependencias adicionales:

```properties
logging.structured.format.console=ecs
logging.structured.format.file=ecs
logging.file.name=/var/log/app/despacho.json
logging.structured.ecs.service.name=${spring.application.name}
logging.structured.ecs.service.environment=${ENTORNO:local}
```

Cada línea es un objeto JSON —con marca de tiempo, nivel, servicio, entorno y
mensaje— en lugar de texto plano que habría que desarmar con expresiones
regulares:

```json
{"@timestamp":"2026-11-29T21:39:54.177Z","log":{"level":"WARN",
 "logger":"com.citt.persistence.services.DespachoServiceImpl"},
 "service":{"name":"despacho","environment":"local"},
 "message":"Intento de eliminar un despacho inexistente id=7777"}
```

Las operaciones que **cambian estado** se registran en `INFO` (alta,
actualización y baja, con el identificador afectado) y los intentos sobre
registros inexistentes en `WARN`. No se vuelcan cuerpos de petición completos ni
datos personales.

> El `Dockerfile` crea `/var/log/app` y se lo asigna al usuario `1001`. Sin eso
> el contenedor —que **no** corre como root— falla al abrir el fichero con
> `java.io.FileNotFoundException: /var/log/app/despacho.json (Permission denied)`.

**Centralización.** Los dos microservicios escriben a un volumen compartido que
lee **Promtail**, que interpreta el JSON, promueve `nivel` y `servicio` a
etiquetas y envía las líneas a **Loki**. Grafana consulta Loki como un origen de
datos más, de modo que los logs se leen **junto a las métricas, en el mismo
tablero y sobre el mismo rango de tiempo**, sin entrar contenedor por contenedor
con `docker compose logs`.

| Consulta LogQL | Qué entrega |
|----------------|-------------|
| `{job="microservicios"}` | Flujo completo de ambos servicios |
| `{servicio="despacho", nivel="WARN"}` | Solo las advertencias de este servicio |
| `sum by (servicio, nivel) (count_over_time({job="microservicios", nivel=~"WARN\|ERROR"}[1m]))` | Advertencias y errores por minuto: es el panel del tablero |

La retención es de **72 horas** (`retention_period` en
`observabilidad/loki/loki.yml`): alcanza para investigar un incidente reciente
sin que el volumen crezca sin control en un entorno de desarrollo.

## ☁️ Despliegue en el clúster EKS

### Entorno desplegado

| Elemento | Valor |
|----------|-------|
| Cuenta AWS | `159719490741` (AWS Academy Learner Lab) |
| Región | `us-east-1` |
| Clúster | `innovatech-eks`, Kubernetes 1.37 |
| Grupo de nodos | `innovatech-nodes`: 3× EC2 `t3.medium` en tres zonas de disponibilidad |
| Rol del plano de control | `LabEksClusterRole` |
| Rol de los nodos | `LabEksNodeRole` (ver [🚧 Limitaciones](#-limitaciones-del-entorno-del-laboratorio)) |
| Namespace de la aplicación | `innovatech` |

Las credenciales del laboratorio son temporales y su política es fija: no se
pueden ampliar desde la cuenta del alumno. Eso condiciona parte del diseño y
está documentado en
[🚧 Limitaciones del entorno del laboratorio](#-limitaciones-del-entorno-del-laboratorio).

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

En el despliegue automatizado este paso no es manual: `deploy-eks.yml` crea o
actualiza el Secret desde el secreto de repositorio `DB_PASSWORD` y se detiene
antes de aplicar nada si ese valor viene vacío. El motivo de las dos cosas —la
validación previa y la anotación con el hash de la contraseña que acompaña al
`apply`— está en
[🧭 Decisiones técnicas sustentadas en los datos](#-decisiones-técnicas-sustentadas-en-los-datos).

### Desplegar

```bash
# Base de datos: Namespace innovatech + StorageClass gp3 + PVC + Deployment + Service
kubectl apply -f k8s/postgres.yaml
kubectl rollout status deployment/postgres -n innovatech

# Microservicio: Deployment + Service + HPA
kubectl apply -f k8s/despacho.yaml
kubectl rollout status deployment/despacho -n innovatech
```

`k8s/postgres.yaml` contiene, en un solo archivo, el `Namespace` `innovatech`,
la `StorageClass` `gp3` (provisionador `ebs.csi.aws.com`,
`volumeBindingMode: WaitForFirstConsumer`), el `PersistentVolumeClaim` de 5 Gi,
el `Deployment` de `postgres:16` con su `readinessProbe` (`pg_isready`) y el
`Service` ClusterIP. El Service se llama exactamente **`postgres`** porque es el
valor que los Deployment de `venta` y `despacho` ya traen en su variable
`DB_ENDPOINT`: la resolución es por DNS interno del clúster (CoreDNS).

El volumen montado en el pod de la base es, en este entorno, un `emptyDir`: el
`PersistentVolumeClaim` queda declarado pero no se aprovisiona, porque el
controlador EBS CSI no tiene permisos en el laboratorio. La base funciona y
responde, pero **pierde los datos cuando el pod se recrea**. En un entorno sin
esa restricción corresponde volver al `PersistentVolumeClaim`; el detalle del
diagnóstico está en
[🧭 Decisiones técnicas sustentadas en los datos](#-decisiones-técnicas-sustentadas-en-los-datos).

El microservicio queda como `despacho-service:8081` (ClusterIP), consumido por
el frontend vía DNS interno del clúster (CoreDNS).

### Estado verificado del despliegue

Último despliegue ejecutado por el pipeline sobre `main`. El namespace
`innovatech` quedó con **cinco pods en ejecución**:

| Pod | Réplicas en ejecución |
|-----|-----------------------|
| `venta` | 2 |
| `despacho` | 2 |
| `postgres` | 1 |

La verificación del rollout cerró en verde para los dos microservicios:

```
deployment "venta" successfully rolled out
deployment "despacho" successfully rolled out
```

El job `build-push-deploy` de este repositorio es el que espera y verifica el
rollout de `despacho`; `venta` se despliega desde su propio repositorio sobre el
mismo namespace.

La evidencia del lado de CloudWatch (flujos de registro del plano de control y
pods de los agentes) está en
[🔭 Observabilidad en la nube](#-observabilidad-en-la-nube-eks--cloudwatch).

---

## 🧩 Sobre el clúster (escalabilidad y disponibilidad)

EKS separa el clúster en dos planos (equivalente a manager/worker):

| Rol | En EKS | Función |
|-----|--------|---------|
| **Manager** | Plano de control (gestionado por AWS) | API server, scheduler, etcd |
| **Worker** | Node group `innovatech-nodes` (3× EC2 `t3.medium`) | Ejecutan los pods |

- **Alta disponibilidad:** 3 nodos en 3 zonas de disponibilidad distintas; si un
  nodo/pod cae, Kubernetes lo reprograma automáticamente (self-healing). El
  grupo partió con 2 nodos y se escaló a 3 por el límite de pods por nodo que
  mostró el planificador: ver
  [🧭 Decisiones técnicas sustentadas en los datos](#-decisiones-técnicas-sustentadas-en-los-datos).
- **Escalar nodos (workers):** es el comando con el que se pasó de 2 a 3 nodos.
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
el CPU promedio supera el **50%** (`minReplicas: 2` para que el
`topologySpreadConstraints` mantenga réplicas vivas en zonas de disponibilidad
distintas):

```bash
kubectl get hpa -n innovatech          # ver estado del autoscaling
kubectl top pods -n innovatech         # ver consumo de CPU/memoria
```

---

## 🔭 Observabilidad en la nube (EKS + CloudWatch)

El clúster **`innovatech-eks`**, en la región **`us-east-1`**, envía los
registros de su plano de control a Amazon CloudWatch y tiene instalado el
complemento de observabilidad de Container Insights.

### Container Insights en modo OTel

El complemento de observabilidad de CloudWatch despliega en el clúster un
*collector* de **OpenTelemetry** que recolecta métricas de nodos, pods y
contenedores. La aplicación no cambia: es la misma clase de información que
cAdvisor entrega en el stack local (CPU, memoria, reinicios de contenedor), pero
tomada del clúster real y correlacionada con los objetos de Kubernetes.

El complemento quedó instalado y sus pods corren. El namespace
`amazon-cloudwatch` tiene **12 pods en ejecución**: el controlador de
observabilidad, tres `cloudwatch-agent` (uno por nodo), el `cluster-scraper` y
tres `fluent-bit`, entre otros.

**Lo que no entrega en este entorno.** Los agentes se ejecutan pero **no pueden
escribir en CloudWatch**: el rol de los nodos no tiene
`CloudWatchAgentServerPolicy` y el laboratorio no permite adjuntarla. En
consecuencia **Container Insights no recibe métricas** y no existen grupos de
registro `/aws/containerinsights/`. Los registros del plano de control sí
llegan, porque los escribe EKS con el rol del clúster y no el agente. El
mensaje de error y el detalle están en
[🚧 Limitaciones del entorno del laboratorio](#-limitaciones-del-entorno-del-laboratorio).
Mientras eso no cambie, las métricas de CPU, memoria y latencia se observan en
el stack local de Prometheus y Grafana y con `kubectl top`.

### Registros del plano de control

Los **cinco tipos de registro** que EKS puede emitir están habilitados y llegan
al grupo de CloudWatch Logs `/aws/eks/innovatech-eks/cluster`, que tiene **12
flujos activos** (`kube-apiserver`, `kube-apiserver-audit`, `authenticator`,
`cloud-controller-manager`, entre otros):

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

### Qué quedó fuera

Tres operaciones del diseño original no se pudieron ejecutar por la política de
permisos del laboratorio: la supervisión de red de contenedores, EKS Pod
Identity y la escritura de los agentes en CloudWatch. Cada una queda registrada
con su mensaje de error en la sección siguiente.

---

## 🚧 Limitaciones del entorno del laboratorio

El despliegue corre sobre **AWS Academy Learner Lab**, donde la identidad es un
rol temporal (`voclabs`) con una política fija: la cuenta del alumno no puede
crear ni modificar políticas de IAM. Tres operaciones del diseño original
quedaron fuera de alcance. Se registran con el mensaje de error textual porque
son la causa directa de varias de las decisiones de
[🧭 Decisiones técnicas sustentadas en los datos](#-decisiones-técnicas-sustentadas-en-los-datos).

### 1. Supervisión de red de contenedores

Al crear el clúster con la observabilidad de red activada:

```
User: arn:aws:sts::159719490741:assumed-role/voclabs/user4931015=max.hernandezg@duocuc.cl is not authorized
to perform: networkflowmonitor:ListMonitors on resource: arn:aws:networkflowmonitor:us-east-1:159719490741:monitor/*
because no identity-based policy allows the networkflowmonitor:ListMonitors action
```

El **mapa de servicios** de Container Insights depende de **Network Flow
Monitor**, servicio que el laboratorio no autoriza. Consecuencia: no hay mapa de
servicios ni tabla de flujo. Las dependencias entre `venta`, `despacho` y la
base quedan descritas en [🏗️ Arquitectura](#-arquitectura) en vez de observadas.

### 2. EKS Pod Identity

Al asociar el rol `LabRole` a las cuentas de servicio `ebs-csi-controller-sa` y
`cloudwatch-agent`, la consola respondió:

```
Trust policy of the role provided is invalid.
```

Pod Identity exige que el rol confíe en `pods.eks.amazonaws.com`, y el
laboratorio no permite editar políticas de confianza de IAM. Resultado: los
complementos no reciben credenciales propias y quedan dependiendo del rol de
instancia de los nodos, que es la limitación siguiente.

### 3. Permisos del rol de los nodos

`LabEksNodeRole` tiene exactamente tres políticas adjuntas:

| Política adjunta | Qué habilita |
|------------------|--------------|
| `AmazonEC2ContainerRegistryReadOnly` | Descargar las imágenes desde ECR |
| `AmazonEKS_CNI_Policy` | Asignar direcciones IP a los pods (CNI de VPC) |
| `AmazonEKSWorkerNodePolicy` | Registrar el nodo en el clúster |

No incluye `CloudWatchAgentServerPolicy`. Al intentar adjuntarla:

```
User: ... is not authorized to perform: iam:AttachRolePolicy on resource: role ...LabEksNodeRole...
because no identity-based policy allows the iam:AttachRolePolicy action
```

Esto afecta a los dos complementos que dependen de ese rol:

- **Agente de CloudWatch y `fluent-bit`:** se ejecutan pero no pueden escribir.
  Container Insights no recibe métricas y no existen grupos de registro
  `/aws/containerinsights/`. Los registros del plano de control sí llegan,
  porque los escribe EKS con el rol del clúster y no el agente.
- **Controlador EBS CSI:** no puede crear volúmenes, por lo que el
  `PersistentVolumeClaim` de la base nunca se aprovisiona. La decisión tomada a
  partir de ese dato está en
  [🧭 Decisiones técnicas sustentadas en los datos](#-decisiones-técnicas-sustentadas-en-los-datos).

---

## ✅ Cumplimiento y calidad

El job `analisis-seguridad` del CI ejecuta **tres compuertas en orden** dentro
del mismo job. Los pasos de un job de GitHub Actions corren en secuencia y el
job se detiene en el primero que falla, por lo que el orden define qué alcanza a
ejecutarse:

| # | Compuerta | Qué revisa | Qué pasa si falla |
|---|-----------|------------|-------------------|
| 1 | `bash scripts/auditoria.sh` | Verificaciones de cumplimiento del propio repositorio: que el `Dockerfile` corra con un usuario distinto de `root`; que no haya credenciales en claro en archivos versionados (incluido `.env.example`, del que solo se toleran los valores de ejemplo declarados en el script); que el quality gate de SonarCloud esté en modo bloqueante en `ci.yml`; que Snyk corra con `--severity-threshold=high`; que exista `.github/dependabot.yml`; y que JaCoCo esté declarado en `pom.xml` | Imprime cada verificación con `OK` o `FALLA`, el total de verificaciones ejecutadas y el número de fallas, y sale con código 1. Snyk y SonarCloud no se ejecutan |
| 2 | `snyk test --severity-threshold=high` | Vulnerabilidades conocidas en el árbol de dependencias Maven. Se ejecuta el CLI instalado en el runner y no la acción `snyk/actions/maven`: esa acción corre en su propio contenedor pero recibe el `JAVA_HOME` del runner, una ruta que dentro del contenedor no existe, y Maven aborta antes de resolver el árbol | El paso falla y SonarCloud no se ejecuta. Solo cortan el pipeline las vulnerabilidades de severidad alta o crítica: las menores quedan como información |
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

### 🔒 Protección de la rama `main`

Las compuertas del pipeline **solo sirven si no se pueden esquivar**. Sin
protección de rama, un `git push` directo a `main` integra código sin que
ningún check se haya ejecutado y el CI queda como mero informe.

| Regla | Valor |
|-------|-------|
| Pull request obligatorio antes de integrar | Sí |
| Aprobaciones requeridas | 1 |
| Las aprobaciones se descartan al subir cambios nuevos | Sí |
| Check obligatorio | `Compilar y ejecutar pruebas` |
| La rama debe estar al día con `main` antes de integrar | Sí |
| Conversaciones resueltas antes de integrar | Sí |
| Force push sobre `main` | Bloqueado |
| Eliminación de `main` | Bloqueado |

**Por qué el check obligatorio es solo el de compilación y pruebas.** El job
`analisis-seguridad` está hoy en rojo por los 35 hallazgos de Snyk sin
corrección dentro de la rama 3.5.x. Exigirlo como check bloqueante dejaría la
rama **congelada**: ningún Pull Request podría integrarse hasta migrar a Spring
Boot 4, ni siquiera uno que solo corrija documentación. Se exige entonces el
check que acredita que el código compila y las pruebas pasan, mientras la
compuerta de seguridad sigue ejecutándose y reportando en cada Pull Request.

Es una decisión **consciente y reversible**: corregidos los hallazgos, el check
de seguridad se suma a la lista de obligatorios.

### Lo que la compuerta encontró de verdad

La compuerta de Snyk no quedó como adorno: detuvo el pipeline de este
repositorio y obligó a corregir dependencias antes de poder continuar.

El proyecto venía con Spring Boot 3.4.4. Con el umbral en `high`, Snyk reportó
**86 vulnerabilidades abiertas** en el árbol transitivo, **21 de ellas
críticas**, y entre ellas una inyección de código arbitrario:

```
Arbitrary Code Injection [CRITICAL] in org.springframework:spring-webmvc@6.2.5
  introduced by ... > spring-boot-starter-web@3.4.4 > spring-webmvc@6.2.5

Total security issues: 86
Open: 86 [ 21 CRITICAL  65 HIGH  0 MEDIUM  0 LOW ]
```

El job quedó en rojo y, por el encadenamiento con `needs` descrito arriba,
`docker-build` y `despliegue-simulado` quedaron en `skipped`: no se construyó
imagen ni se levantó el entorno simulado. Es el comportamiento buscado, y
disparado por una falla real en lugar de por un caso preparado.

**Primera corrección: el parent a 3.5.16.** Trae Spring Framework 6.2.19
—catorce parches por delante de la 6.2.5 reportada—, Tomcat 10.1.55 y Jackson
2.21.4. Los hallazgos bajaron de **86 a 46** y la inyección de código arbitrario
desapareció.

Se mantuvo deliberadamente la rama 3.x. Dependabot había propuesto la 4.1.1,
pero Spring Boot 4 reubica anotaciones de prueba como `@WebMvcTest` y la
compilación falló con `symbol: class WebMvcTest`. Un salto de versión mayor es
una migración con cambios de código, no una actualización de seguridad, y es
justamente la razón por la que `dependabot.yml` excluye
`version-update:semver-major`.

**Segunda corrección: las dependencias que el parent no estaba gobernando.** El
informe de Snyk sobre las 46 restantes dejó ver un defecto que no era de
seguridad sino de consistencia: `spring-boot-starter-data-jpa` tenía
`<version>3.4.3</version>` escrito a mano, de modo que el starter de JPA corría
en una línea de Spring Boot distinta a la del resto del proyecto. Se quitó esa
versión fija para que la herede del parent. Junto con eso se subió `springdoc`
de 2.7.0 a 2.8.17 y se sobrescribieron dos versiones que el parent fija por
debajo de su último parche, mediante propiedades:

```xml
<postgresql.version>42.7.15</postgresql.version>
<micrometer.version>1.16.9</micrometer.version>
```

#### Estado final: por qué el pipeline queda en rojo

Las dos correcciones bajaron los hallazgos de **86 a 35** (10 críticos, 25
altos). Para esos 35 Snyk **no ofrece ninguna versión corregida dentro de la
rama 3.5.x**: sus propuestas apuntan todas a Spring Boot 4.0.x o superior.

```
Upgrade spring-boot-starter-web@3.5.16        to ...@4.0.0  to fix
Upgrade spring-boot-starter-actuator@3.5.16   to ...@4.0.10 to fix
Upgrade spring-boot-starter-test@3.5.16       to ...@4.0.10 to fix
```

La migración **se evaluó en serio**, no se descartó por comodidad: se probó en
la rama `intento-sb4-msv-despacho`, publicada en este repositorio, y *funciona*:
las 20 pruebas pasan y no se toca `src/main/java`. Pero arrastra dos riesgos que no conviene asumir sin más
verificación:

1. **Jackson 3.** Spring Boot 4 lo trae por defecto y activa
   `FAIL_ON_NULL_FOR_PRIMITIVES`. Como la entidad `Despacho` declara
   `private int intento` y `private boolean despachado`, *todo* cuerpo JSON que
   omita esos campos deja de deserializar: el POST pasa de 201 a 400 y el error
   llega sin el envoltorio `ErrorMessage` de la aplicación. Es un cambio del
   contrato de la API, no un detalle de pruebas.
2. **springdoc 2.8.x → 3.x**, salto de versión mayor de una librería de terceros
   cuya interfaz no alcanzó a validarse.

**Se decidió no silenciar los hallazgos.** Se evaluó escribir un `.snyk` con
exclusiones justificadas y fecha de expiración —la práctica habitual cuando no
existe parche— y se descartó: dejaría el pipeline en verde a costa de ocultar 35
vulnerabilidades reales que el equipo no ha corregido.

> El pipeline queda **en rojo a propósito**. Ese rojo es el comportamiento
> correcto de la compuerta, no una falla del proyecto: ante vulnerabilidades
> críticas sin corregir, la construcción se detiene. `docker-build` y
> `despliegue-simulado` quedan en `skipped` como consecuencia, y la evidencia
> que aportaban está cubierta por `deploy-eks.yml` —independiente de esta
> compuerta— y por el tablero de Grafana.

La migración a Spring Boot 4 queda **planificada**, resolviendo el cambio de
contrato en el *binding* de la petición (un DTO propio) en lugar de relajar la
deserialización de toda la aplicación con un interruptor global.


---

## 🧭 Decisiones técnicas sustentadas en los datos

Las métricas, los eventos del clúster y las compuertas del pipeline no son solo
evidencia: son los datos con los que se ajusta la configuración del sistema.

### Decisiones tomadas durante el despliegue

Las seis salieron de un mensaje concreto —un evento del planificador, un error
de la API de AWS, el estado de un pod— y cada una dejó un cambio verificable en
este repositorio.

- **Sin `StorageClass` por defecto.** El pod de la base no se programaba y el
  evento del planificador decía:

  ```
  0/2 nodes are available: pod has unbound immediate PersistentVolumeClaims
  ```

  EKS ya no crea una `StorageClass` por defecto, así que el
  `PersistentVolumeClaim` no tenía con qué resolverse. Se agregó a
  `k8s/postgres.yaml` una clase `gp3` con el provisionador `ebs.csi.aws.com` y
  `volumeBindingMode: WaitForFirstConsumer`, para que el volumen se cree en la
  misma zona de disponibilidad en la que el planificador deja el pod.

- **El volumen nunca se aprovisionó.** Con la clase ya definida, el evento
  cambió a:

  ```
  running PreBind plugin "VolumeBinding": binding volumes: context deadline exceeded
  ```

  El síntoma ya no era la falta de `StorageClass`, sino el controlador EBS CSI
  sin permisos ([limitación 3](#3-permisos-del-rol-de-los-nodos)). Se optó por
  almacenamiento efímero (`emptyDir`) para la base, dejando constancia de que
  pierde persistencia entre reinicios del pod: esperar un volumen que no iba a
  llegar bloqueaba el resto del despliegue. En un entorno sin esa restricción
  corresponde volver al `PersistentVolumeClaim`, que queda declarado en el
  manifiesto.

- **Límite de pods por nodo.** La segunda réplica de cada microservicio no se
  programaba:

  ```
  0/2 nodes are available: 1 Too many pods, 1 node(s) didn't match pod topology spread constraints
  ```

  No era CPU ni memoria: un `t3.medium` admite 17 pods con el CNI de VPC y los
  DaemonSets de observabilidad consumieron ese presupuesto. Las salidas eran
  bajar las réplicas o agregar un nodo. Se escaló `innovatech-nodes` de 2 a 3
  nodos para conservar el reparto entre zonas y la alta disponibilidad que el
  diseño ya expresa en `topologySpreadConstraints` y en `minReplicas: 2` del
  HPA.

- **Tiempo de espera del rollout.** El complemento de observabilidad inyecta en
  cada pod cuatro contenedores init de instrumentación de OpenTelemetry (java,
  nodejs, python y dotnet). En un clúster frío el arranque supera los 180
  segundos que esperaba el pipeline, de modo que el `rollout status` fallaba
  sobre un despliegue que sí terminaba bien. Se subió el tiempo de espera a
  **600 segundos** en `deploy-eks.yml`, en lugar de quitar la verificación.

- **Secreto vacío.** El secreto `DB_PASSWORD` existía en el repositorio pero con
  valor vacío, y la imagen de PostgreSQL se niega a inicializarse sin contraseña
  de superusuario: los cinco pods terminaban en `CrashLoopBackOff` sin una causa
  visible en el pipeline. Se agregó al job de despliegue una validación que lo
  detiene con un mensaje explícito antes de aplicar nada:

  ```
  El secreto DB_PASSWORD esta vacio: PostgreSQL no puede inicializarse
  ```

- **Propagación del secreto.** Actualizar el Secret no bastaba: las variables
  tomadas de un Secret se resuelven al crear el pod, no al reiniciar el
  contenedor, de modo que el pod de la base seguía con el valor anterior. Se
  agregó al Deployment de la base una anotación con el hash de la contraseña
  (`checksum/db-credentials`), que provoca un rollout únicamente cuando la clave
  cambia, sin recrear la base en cada despliegue.

### Ajustes a partir de las métricas

Cada decisión de abajo se toma comparando una métrica concreta con un valor que
está escrito en este repositorio.

- **Dimensionar `requests` y `limits` del Deployment.**
  `container_memory_usage_bytes{name="despacho"}` se compara con los valores de
  `k8s/despacho.yaml`: `requests.memory: 512Mi` y `limits.memory: 1Gi`. Si el
  consumo en régimen estable se mantiene muy por debajo del *request*, bajarlo
  permite que el *scheduler* acomode más pods en los tres nodos `t3.medium`; si
  se acerca al límite de 1 Gi, hay que subirlo antes de que el kubelet mate el
  contenedor por OOM. En este clúster el techo que apareció primero no fue la
  memoria sino el número de pods por nodo, como muestra la decisión sobre el
  grupo de nodos. El mismo razonamiento aplica a
  `container_cpu_usage_seconds_total` frente a `requests.cpu: 250m` y
  `limits.cpu: 1000m`.
- **Decidir si subir réplicas en el HPA.** El `HorizontalPodAutoscaler` escala
  por CPU al 50% entre 2 y 3 réplicas. Si la **latencia p95** sube mientras la
  CPU se mantiene bajo el 50%, el cuello de botella no es CPU y agregar réplicas
  no lo resuelve: el dato apunta a la base de datos o al pool de conexiones. Si
  p95 sube junto con la CPU y el HPA ya está en `maxReplicas: 3`, el límite es
  el techo del propio HPA y corresponde subirlo, teniendo en cuenta que
  `topologySpreadConstraints` con `maxSkew: 1` y `whenUnsatisfiable:
  DoNotSchedule` exige capacidad libre en las tres zonas de disponibilidad: es
  exactamente lo que faltaba cuando el grupo de nodos tenía dos nodos.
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
  los `initialDelaySeconds` de las sondas (40 s y 90 s), que junto con los
  contenedores init de instrumentación son hoy la mayor espera del arranque en
  el clúster. La **cobertura de JaCoCo** que SonarCloud evalúa indica
  dónde escribir las próximas pruebas: las clases con cobertura baja son las que
  harán fallar el quality gate en el siguiente cambio que las toque.

---

## 📸 Evidencia de ejecución

Las capturas están en `docs/evidencia/`. **No ilustran una configuración: son el
estado observado del sistema corriendo.**

### En el clúster

![Pods en ejecución en EKS](docs/evidencia/01-pods-ejecutando-eks.jpg)

![Pods tras el despliegue automatizado](docs/evidencia/07-pods-tras-despliegue-automatizado.jpg)

El mismo namespace tras una ejecución posterior del workflow. Las cuatro
réplicas de venta y despacho aparecen creadas **hace tres y cuatro minutos**,
mientras `postgres` sigue con cinco horas de vida: el despliegue sustituyó solo
las aplicaciones y **no tocó la base de datos**, que es justo lo que se busca.

Los cinco pods del namespace `innovatech` en `Running`: las réplicas de venta y
despacho más la base de datos. Es el resultado del workflow `deploy-eks.yml`,
no de un `kubectl apply` a mano.

![Nodos y grupo de nodos](docs/evidencia/03-nodos-y-grupo-eks.jpg)

El grupo de nodos, ampliado de dos a tres cuando el planificador dejó de poder
ubicar pods: una `t3.medium` admite **17 pods** como máximo y los
`topologySpreadConstraints` impedían amontonarlos en el nodo restante.

![Registros del plano de control en CloudWatch](docs/evidencia/02-cloudwatch-logs-plano-control.jpg)

Los flujos del plano de control llegando a CloudWatch Logs bajo
`/aws/eks/innovatech-eks/cluster`.

### Métricas y logs

![Tablero de Grafana](docs/evidencia/04-grafana-dashboard-microservicios.jpg)

El tablero bajo carga real: disponibilidad, peticiones por segundo, errores 5xx
en cero, latencia p95 y el diente de sierra que deja el recolector de basura en
la memoria de la JVM.

![Logs en Grafana vía Loki](docs/evidencia/06-grafana-logs-loki.jpg)

Los logs consultados **desde el mismo tablero**, con `nivel` y `servicio` como
etiquetas: altas en `INFO`, intentos sobre identificadores inexistentes en
`WARN`.

![Paneles de cAdvisor sin datos](docs/evidencia/05-grafana-paneles-cadvisor-sin-datos.jpg)

Se incluye también **la limitación**: sobre Docker Desktop los dos paneles de
cAdvisor quedan vacíos, por la razón que explica la sección de observabilidad.
Sobre un host Linux se llenan sin cambios.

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
