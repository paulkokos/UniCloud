package com.unicloud.backend.config;

import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.csrf;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.unicloud.backend.service.UserService;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.json.JsonCompareMode;
import org.springframework.test.web.servlet.MockMvc;

/**
 * Deny-by-default rules, tested through the full filter chain.
 *
 * <p>Requests carry the real context path (/api), so the URLs match what a client calls.
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class SecurityConfigTest {

    private static final String CONTEXT_PATH = "/api";
    private static final String USERS_URL = CONTEXT_PATH + "/users";

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private UserService userService;

    @Test
    void anonymousGetOnUsersIsRefused() throws Exception {
        mockMvc.perform(get(USERS_URL).contextPath(CONTEXT_PATH))
                .andExpect(status().isForbidden());

        verifyNoInteractions(userService);
    }

    @Test
    void anonymousDeleteOnUserIsRefused() throws Exception {
        // With a valid CSRF token, so the request is refused for missing authentication
        mockMvc.perform(delete(USERS_URL + "/" + UUID.randomUUID())
                        .contextPath(CONTEXT_PATH)
                        .with(csrf()))
                .andExpect(status().isForbidden());

        verifyNoInteractions(userService);
    }

    @Test
    void authenticatedDeleteWithoutCsrfTokenIsRefused() throws Exception {
        mockMvc.perform(delete(USERS_URL + "/" + UUID.randomUUID())
                        .contextPath(CONTEXT_PATH)
                        .with(user("test-user")))
                .andExpect(status().isForbidden());

        verifyNoInteractions(userService);
    }

    @Test
    void authenticatedGetOnUsersIsAllowed() throws Exception {
        when(userService.getAllUsers()).thenReturn(List.of());

        mockMvc.perform(get(USERS_URL).contextPath(CONTEXT_PATH).with(user("test-user")))
                .andExpect(status().isOk());
    }

    @Test
    void anonymousHealthCheckIsPublicAndShowsOnlyTheStatus() throws Exception {
        mockMvc.perform(get(CONTEXT_PATH + "/actuator/health").contextPath(CONTEXT_PATH))
                .andExpect(status().isOk())
                .andExpect(content().json("{\"status\":\"UP\"}", JsonCompareMode.STRICT));
    }

    @Test
    void anonymousAccessToHealthComponentsIsRefused() throws Exception {
        mockMvc.perform(get(CONTEXT_PATH + "/actuator/health/db").contextPath(CONTEXT_PATH))
                .andExpect(status().isForbidden());
    }

    @Test
    void anonymousAccessToOtherActuatorEndpointsIsRefused() throws Exception {
        mockMvc.perform(get(CONTEXT_PATH + "/actuator/metrics").contextPath(CONTEXT_PATH))
                .andExpect(status().isForbidden());
        mockMvc.perform(get(CONTEXT_PATH + "/actuator/info").contextPath(CONTEXT_PATH))
                .andExpect(status().isForbidden());
    }

    @Test
    void anonymousRequestToUnknownPathIsRefused() throws Exception {
        mockMvc.perform(get(CONTEXT_PATH + "/anything").contextPath(CONTEXT_PATH))
                .andExpect(status().isForbidden())
                .andExpect(content().string(""));
    }
}
