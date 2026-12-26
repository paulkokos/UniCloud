package com.unicloud.backend;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.csrf;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import com.unicloud.backend.repository.UserRepository;
import java.util.UUID;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.json.JsonCompareMode;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

/**
 * The real application against a real, empty PostgreSQL.
 *
 * <p>Flyway runs the migrations, Hibernate validates the schema, and every request goes through
 * the real security filter chain and real database transactions. The H2 unit tests cannot catch
 * PostgreSQL-specific problems such as the autocommit bug fixed together with this test.
 */
@Tag("integration")
@Testcontainers
@SpringBootTest
@AutoConfigureMockMvc
class UserApiPostgresIT {

    private static final String CONTEXT_PATH = "/api";
    private static final String USERS_URL = CONTEXT_PATH + "/users";

    @Container
    static final PostgreSQLContainer<?> POSTGRES = new PostgreSQLContainer<>("postgres:15-alpine");

    // Dynamic properties win over environment variables such as SPRING_DATASOURCE_URL,
    // so the test always uses this container.
    @DynamicPropertySource
    static void databaseProperties(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", POSTGRES::getJdbcUrl);
        registry.add("spring.datasource.username", POSTGRES::getUsername);
        registry.add("spring.datasource.password", POSTGRES::getPassword);
    }

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private UserRepository userRepository;

    @Test
    void healthIsUpAndShowsOnlyTheStatus() throws Exception {
        mockMvc.perform(api(get(CONTEXT_PATH + "/actuator/health")))
                .andExpect(status().isOk())
                .andExpect(content().json("{\"status\":\"UP\"}", JsonCompareMode.STRICT));
    }

    @Test
    void authenticatedUserCanCreateReadListAndDeleteUsers() throws Exception {
        String id = createUser("alice");

        mockMvc.perform(api(get(USERS_URL + "/" + id)).with(user("test-user")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.username").value("alice"))
                .andExpect(jsonPath("$.passwordHash").doesNotExist());

        mockMvc.perform(api(get(USERS_URL)).with(user("test-user")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id == '" + id + "')]").exists());

        mockMvc.perform(api(delete(USERS_URL + "/" + id)).with(user("test-user")).with(csrf()))
                .andExpect(status().isNoContent());

        assertThat(userRepository.findById(UUID.fromString(id))).isEmpty();
    }

    @Test
    void anonymousGetAndDeleteAreRefusedAndChangeNothing() throws Exception {
        String id = createUser("bob");

        mockMvc.perform(api(get(USERS_URL)))
                .andExpect(status().isForbidden());
        mockMvc.perform(api(get(USERS_URL + "/" + id)))
                .andExpect(status().isForbidden());
        // With a valid CSRF token, so the request is refused for missing authentication
        mockMvc.perform(api(delete(USERS_URL + "/" + id)).with(csrf()))
                .andExpect(status().isForbidden());

        assertThat(userRepository.findById(UUID.fromString(id))).isPresent();
    }

    /** Creates a user as the authenticated test user and returns its id. */
    private String createUser(String username) throws Exception {
        String body = """
                {"username": "%s", "email": "%s@example.com", "password": "a-long-test-password"}
                """.formatted(username, username);

        String response = mockMvc.perform(api(post(USERS_URL))
                        .with(user("test-user"))
                        .with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();

        return JsonPath.read(response, "$.id");
    }

    /** Adds the servlet context path, as a real request to the running application has it. */
    private static MockHttpServletRequestBuilder api(MockHttpServletRequestBuilder request) {
        return request.contextPath(CONTEXT_PATH);
    }
}
