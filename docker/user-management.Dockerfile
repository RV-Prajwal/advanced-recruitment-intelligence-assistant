# User Management Service Dockerfile
FROM openjdk:17-jdk-slim

WORKDIR /app

# Copy the JAR file
COPY backend/user-management-service/target/*.jar app.jar

# Create non-root user for security
RUN addgroup --system appgroup && adduser --system appuser --ingroup appgroup
RUN chown -R appuser:appgroup /app
USER appuser

# Expose port
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=40s --retries=3 \
    CMD curl -f http://localhost:8080/actuator/health || exit 1

# Run the application
ENTRYPOINT ["java", "-jar", "app.jar", "--spring.profiles.active=docker"]
