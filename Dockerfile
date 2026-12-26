# Multi-stage build for the UniCloud backend.

# ---- Build stage: compile and package with Maven ----
FROM maven:3.9-eclipse-temurin-17 AS build

WORKDIR /app

# Maven configuration first, for better layer caching
COPY pom.xml checkstyle.xml suppressions.xml owasp-suppressions.xml ./
COPY unicloud-common/pom.xml unicloud-common/
COPY unicloud-backend/pom.xml unicloud-backend/
COPY unicloud-desktop/pom.xml unicloud-desktop/

# Source code of the modules the backend needs
COPY unicloud-common/src unicloud-common/src
COPY unicloud-backend/src unicloud-backend/src

RUN mvn -B clean package -DskipTests -pl unicloud-backend -am

# ---- Runtime stage: JRE only, non-root ----
FROM eclipse-temurin:17-jre-alpine AS production

RUN addgroup -g 1001 -S unicloudapp && \
    adduser -u 1001 -S unicloudapp -G unicloudapp

WORKDIR /app

# The jar stays owned by root, so the application user cannot change it.
# The application logs to stdout and needs no writable directory of its own.
COPY --from=build /app/unicloud-backend/target/*.jar app.jar

USER unicloudapp

EXPOSE 8080

# wget comes with BusyBox in the base image, so no extra package is installed.
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD wget -q -O /dev/null http://localhost:8080/api/actuator/health || exit 1

ENV JAVA_OPTS="-Xms512m -Xmx1024m -XX:+UseG1GC -XX:MaxGCPauseMillis=200 -XX:+UseStringDeduplication"

# exec replaces the shell with java: java is PID 1 and receives SIGTERM from docker stop.
ENTRYPOINT ["sh", "-c", "exec java $JAVA_OPTS -jar app.jar"]
