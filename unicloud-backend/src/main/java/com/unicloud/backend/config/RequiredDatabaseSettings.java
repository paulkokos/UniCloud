package com.unicloud.backend.config;

import java.util.List;
import org.springframework.context.ApplicationContextInitializer;
import org.springframework.context.ConfigurableApplicationContext;
import org.springframework.core.env.Environment;

/**
 * Refuses to start without database settings.
 *
 * <p>application.yml takes the database URL, user and password from DB_URL, DB_USERNAME and
 * DB_PASSWORD, with no defaults. When such a variable is missing, Spring Boot would keep the
 * placeholder text (for example "${DB_PASSWORD}") as the value and only fail later, if the database
 * rejects it. This check runs before any bean is created and stops the startup with a clear message.
 * It never logs the values.
 */
public class RequiredDatabaseSettings
    implements ApplicationContextInitializer<ConfigurableApplicationContext> {

  static final List<String> REQUIRED = List.of(
      "spring.datasource.url", "spring.datasource.username", "spring.datasource.password");

  @Override
  public void initialize(ConfigurableApplicationContext context) {
    check(context.getEnvironment());
  }

  static void check(Environment environment) {
    for (String key : REQUIRED) {
      // Throws "Could not resolve placeholder 'DB_...'" when the variable is not set.
      String value = environment.getProperty(key);
      if (value == null || value.isBlank()) {
        throw new IllegalStateException(
            key + " is empty: set DB_URL, DB_USERNAME and DB_PASSWORD");
      }
    }
  }
}
