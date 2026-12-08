package com.example.todo;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.SpringBootTest.WebEnvironment;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.test.annotation.DirtiesContext;

/** 実際にサーバーを起動して API を叩く。テストごとにデータを作り直すため、毎回起動し直す。 */
@SpringBootTest(webEnvironment = WebEnvironment.RANDOM_PORT, properties = "todo.seed=false")
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_EACH_TEST_METHOD)
class TodoApiIntegrationTest {

    @LocalServerPort
    int port;

    Api api;

    @BeforeEach
    void setUp() {
        api = new Api(port);
    }

    @Test
    void createAndGet() {
        Api.Response created = api.post("/todos", "{\"title\":\"買い物\",\"due\":\"2030-01-02\"}");
        assertEquals(201, created.status());
        assertTrue(created.body().contains("\"id\":1"), created.body());
        Api.Response got = api.get("/todos/1");
        assertEquals(200, got.status());
        assertTrue(got.body().contains("\"due\":\"2030-01-02\""), got.body());
    }

    @Test
    void listFirstPage() {
        for (int i = 1; i <= 5; i++) {
            api.post("/todos", "{\"title\":\"t" + i + "\"}");
        }
        Api.Response r = api.get("/todos?page=0&size=2");
        assertEquals(200, r.status());
        assertTrue(r.body().contains("\"total\":5"), r.body());
        assertTrue(r.body().contains("\"title\":\"t1\""), r.body());
        assertTrue(r.body().contains("\"title\":\"t2\""), r.body());
    }

    @Test
    void patchMarksDone() {
        api.post("/todos", "{\"title\":\"a\"}");
        Api.Response r = api.patch("/todos/1", "{\"done\":true}");
        assertEquals(200, r.status());
        assertTrue(r.body().contains("\"done\":true"), r.body());
    }

    @Test
    void deleteThenNotFound() {
        api.post("/todos", "{\"title\":\"a\"}");
        assertEquals(204, api.delete("/todos/1").status());
        assertEquals(404, api.get("/todos/1").status());
    }

    @Test
    void blankTitleIsBadRequest() {
        assertEquals(400, api.post("/todos", "{\"title\":\" \"}").status());
    }

    @Test
    void badPageSizeIsBadRequest() {
        assertEquals(400, api.get("/todos?size=0").status());
    }
}
