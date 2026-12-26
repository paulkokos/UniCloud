package com.unicloud.backend.config;

import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;
import org.springframework.mock.env.MockEnvironment;

class RequiredDatabaseSettingsTest {

    private static MockEnvironment allSet() {
        return new MockEnvironment()
                .withProperty("spring.datasource.url", "jdbc:postgresql://db:5432/unicloud")
                .withProperty("spring.datasource.username", "unicloud_user")
                .withProperty("spring.datasource.password", "a-real-secret");
    }

    @Test
    void acceptsCompleteSettings() {
        assertThatCode(() -> RequiredDatabaseSettings.check(allSet())).doesNotThrowAnyException();
    }

    @Test
    void refusesUnresolvedEnvironmentVariable() {
        // What application.yml gives when DB_PASSWORD is not set
        MockEnvironment environment = allSet().withProperty("spring.datasource.password", "${DB_PASSWORD}");

        assertThatThrownBy(() -> RequiredDatabaseSettings.check(environment))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("DB_PASSWORD");
    }

    @Test
    void refusesEmptyValue() {
        MockEnvironment environment = allSet().withProperty("spring.datasource.password", " ");

        assertThatThrownBy(() -> RequiredDatabaseSettings.check(environment))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("spring.datasource.password");
    }

    @Test
    void refusesMissingValue() {
        MockEnvironment environment = new MockEnvironment()
                .withProperty("spring.datasource.url", "jdbc:postgresql://db:5432/unicloud")
                .withProperty("spring.datasource.password", "a-real-secret");

        assertThatThrownBy(() -> RequiredDatabaseSettings.check(environment))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("spring.datasource.username");
    }

    @Test
    void errorMessageDoesNotContainTheSecret() {
        MockEnvironment environment = allSet().withProperty("spring.datasource.url", " ");

        assertThatThrownBy(() -> RequiredDatabaseSettings.check(environment))
                .hasMessageNotContaining("a-real-secret");
    }
}
