package com.example.todo;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.SpringBootTest.WebEnvironment;
import org.springframework.boot.test.web.server.LocalServerPort;

@SpringBootTest(webEnvironment = WebEnvironment.RANDOM_PORT, properties = "todo.seed=true")
class SampleDataLoaderTest {

    @LocalServerPort
    int port;

    @Test
    void loadsFiveSamples() {
        Api.Response r = new Api(port).get("/todos?page=0&size=10");
        assertEquals(200, r.status());
        assertTrue(r.body().contains("\"total\":5"), r.body());
    }
}
