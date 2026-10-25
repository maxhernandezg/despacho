# Microservicio Despacho — Despliegue Cloud-Native en AWS EKS

Microservicio **despacho** (Spring Boot) del sistema de gestión de despachos de
**Innovatech**, desplegado en un clúster **Kubernetes (AWS EKS)** con pipeline
**CI/CD** automatizado y una capa **serverless** (Lambda + SQS + API Gateway).

---

## Equipo

| Integrante | Usuario de GitHub | Rol en el encargo |
|------------|-------------------|-------------------|
| Maximiliano Hernandez Gallardo | [@maxhernandezg](https://github.com/maxhernandezg) | Configuracion del repositorio, pipeline de CI/CD y revision de PRs |
| Marcos del Canto Vargas | [@MarcosdelCanto](https://github.com/MarcosdelCanto) | Documentacion de convenciones, pruebas y revision de PRs |

Ambos integrantes figuran como *code owners* del repositorio
(`.github/CODEOWNERS`), por lo que GitHub solicita automaticamente su
revision en cada Pull Request.

Asignatura **DOY0101 — Ingenieria DevOps** · Evaluacion Parcial N°2 ·
Repositorio: `maxhernandezg/msv-despacho`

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
| 2 | `analisis-seguridad` | CI | `build-test` | Analisis estatico en **SonarCloud** (`sonar:sonar`) sobre el proyecto `maxhernandezg_msv-despacho`, con `-Dsonar.qualitygate.wait=true`: el job espera el veredicto del **quality gate** y falla si no se cumple |
| 3 | `docker-build` | CI | `build-test` + `analisis-seguridad` | `docker build` de la imagen etiquetada con el SHA del commit. Valida que el `Dockerfile` multi-stage construye; no publica la imagen |
| 4 | `despliegue-simulado` | CI | `docker-build` | Clona el repositorio hermano `msv_ventas`, genera el `.env` desde `.env.example` y levanta el stack con `docker compose up -d --build`. Verifica con `curl` que `venta` (8080) y `despacho` (8081) responden, muestra `docker compose logs` si falla y apaga el stack con `docker compose down -v` |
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
fallan no se ejecuta el analisis; si el **quality gate de SonarCloud falla no se
construye la imagen**, no se levanta el entorno simulado y no hay nada que el CD
pueda desplegar. No existe ninguna ruta que llegue a ECR o a EKS sin haber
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
| Dependencias | Dependabot |
| Serverless | AWS Lambda, SQS, API Gateway |
| Observabilidad | CloudWatch Container Insights |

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
├── docker-compose.yml      # Stack local: postgres + venta + despacho
├── mvnw / .mvn/            # Maven Wrapper (misma version de Maven para todos)
└── pom.xml                 # Dependencias Maven
```

---

## 🐳 Levantar el stack completo en local

`docker-compose.yml` levanta los tres contenedores del sistema: la base
**PostgreSQL 16**, el microservicio `venta` (8080) y el microservicio `despacho`
(8081). Como el stack incluye los dos microservicios, ambos repositorios deben
estar clonados **como carpetas hermanas**:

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
docker compose ps        # estado de los tres contenedores
docker compose logs -f   # seguir los logs
docker compose down      # apagar (agregar -v para borrar tambien los datos)
```

Endpoints: `GET http://localhost:8081/api/v1/despachos` y
`GET http://localhost:8080/api/v1/ventas`.

> **`.env` no se versiona.** Esta en `.gitignore` y contiene las credenciales de
> la base. Lo que se versiona es `.env.example`, con los valores de ejemplo para
> desarrollo local. Es el mismo archivo que el job `despliegue-simulado` del CI
> genera con `cp .env.example .env` antes de levantar el stack.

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

El `HorizontalPodAutoscaler` escala el microservicio entre 1 y 3 réplicas cuando
el CPU promedio supera el **50%**:

```bash
kubectl get hpa -n innovatech          # ver estado del autoscaling
kubectl top pods -n innovatech         # ver consumo de CPU/memoria
```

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
