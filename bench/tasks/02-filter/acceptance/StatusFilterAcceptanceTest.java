package com.example.todo;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.SpringBootTest.WebEnvironment;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.test.annotation.DirtiesContext;

@SpringBootTest(webEnvironment = WebEnvironment.RANDOM_PORT, properties = "todo.seed=false")
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_EACH_TEST_METHOD)
class StatusFilterAcceptanceTest {

    @LocalServerPort
    int port;

    Api api;

    @BeforeEach
    void setUp() {
        api = new Api(port);
        // id 1..6、偶数の id を完了にする
        for (int i = 1; i <= 6; i++) {
            api.post("/todos", "{\"title\":\"t" + i + "\"}");
            if (i % 2 == 0) {
                api.patch("/todos/" + i, "{\"done\":true}");
            }
        }
    }

    @Test
    void doneOnly() {
        Api.Response r = api.get("/todos?status=done&page=0&size=10");
        assertEquals(200, r.status(), r.body());
        assertTrue(r.body().contains("\"total\":3"), r.body());
        assertTrue(r.body().contains("\"title\":\"t2\""), r.body());
        assertFalse(r.body().contains("\"title\":\"t1\""), r.body());
    }

    @Test
    void openOnly() {
        Api.Response r = api.get("/todos?status=open&page=0&size=10");
        assertEquals(200, r.status(), r.body());
        assertTrue(r.body().contains("\"total\":3"), r.body());
        assertTrue(r.body().contains("\"title\":\"t5\""), r.body());
        assertFalse(r.body().contains("\"title\":\"t6\""), r.body());
    }

    @Test
    void paginationAppliesAfterFilter() {
        Api.Response r = api.get("/todos?status=open&page=1&size=2");
        assertEquals(200, r.status(), r.body());
        assertTrue(r.body().contains("\"total\":3"), r.body());
        assertTrue(r.body().contains("\"title\":\"t5\""), r.body());
        assertFalse(r.body().contains("\"title\":\"t1\""), r.body());
    }

    @Test
    void noStatusReturnsAll() {
        Api.Response r = api.get("/todos?page=0&size=10");
        assertTrue(r.body().contains("\"total\":6"), r.body());
    }
}
