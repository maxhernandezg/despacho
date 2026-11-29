FROM maven:3.9-eclipse-temurin-17 AS builder
WORKDIR /app
COPY pom.xml .
RUN mvn dependency:go-offline -B
COPY src ./src
RUN mvn clean package -DskipTests

FROM eclipse-temurin:17-jre
WORKDIR /app
COPY --from=builder /app/target/*.jar despacho.jar
RUN useradd -r -u 1001 spring
RUN mkdir -p /var/log/app && chown 1001:spring /var/log/app
USER 1001
EXPOSE 8081
CMD ["java", "-jar", "despacho.jar"]
