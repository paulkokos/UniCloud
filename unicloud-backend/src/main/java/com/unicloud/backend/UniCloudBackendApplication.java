package com.unicloud.backend;

import com.unicloud.backend.config.RequiredDatabaseSettings;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.autoconfigure.domain.EntityScan;
import org.springframework.boot.autoconfigure.security.servlet.UserDetailsServiceAutoConfiguration;
import org.springframework.context.annotation.ComponentScan;
import org.springframework.data.jpa.repository.config.EnableJpaRepositories;

// No in-memory user with a generated password: authentication is not wired in yet.
@SpringBootApplication(exclude = UserDetailsServiceAutoConfiguration.class)
@EntityScan(basePackages = "com.unicloud.common.model")
@EnableJpaRepositories(basePackages = "com.unicloud.backend.repository")
@ComponentScan(basePackages = { "com.unicloud.backend", "com.unicloud.common" })
public class UniCloudBackendApplication {

  public static void main(String[] args) {
    SpringApplication application = new SpringApplication(UniCloudBackendApplication.class);
    application.addInitializers(new RequiredDatabaseSettings());
    application.run(args);
  }
}
