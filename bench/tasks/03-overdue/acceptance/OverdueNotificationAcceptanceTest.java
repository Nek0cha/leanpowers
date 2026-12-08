package com.example.todo;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.time.LocalDate;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.SpringBootTest.WebEnvironment;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.test.annotation.DirtiesContext;

@SpringBootTest(webEnvironment = WebEnvironment.RANDOM_PORT, properties = "todo.seed=false")
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_EACH_TEST_METHOD)
class OverdueNotificationAcceptanceTest {

    @LocalServerPort
    int port;

    Api api;

    @BeforeEach
    void setUp() {
        api = new Api(port);
        LocalDate today = LocalDate.now();
        api.post("/todos", "{\"title\":\"期限切れ\",\"due\":\"" + today.minusDays(1) + "\"}");   // id 1
        api.post("/todos", "{\"title\":\"期限切れだが完了\",\"due\":\"" + today.minusDays(3) + "\"}"); // id 2
        api.patch("/todos/2", "{\"done\":true}");
        api.post("/todos", "{\"title\":\"今日が期限\",\"due\":\"" + today + "\"}");              // id 3
        api.post("/todos", "{\"title\":\"期限なし\"}");                                            // id 4
    }

    private static int count(String body, String regex) {
        Matcher m = Pattern.compile(regex).matcher(body);
        int n = 0;
        while (m.find()) {
            n++;
        }
        return n;
    }

    @Test
    void scanNotifiesOnlyOverdueOpenTodos() {
        assertEquals(204, api.post("/notifications/scan", "").status());
        Api.Response r = api.get("/notifications");
        assertEquals(200, r.status(), r.body());
        assertTrue(r.body().trim().startsWith("["), r.body());
        assertEquals(1, count(r.body(), "\"todoId\"\\s*:\\s*1[^0-9]"), r.body());
        assertFalse(r.body().matches("(?s).*\"todoId\"\\s*:\\s*[234][^0-9].*"), r.body());
        assertTrue(r.body().contains("\"message\""), r.body());
    }

    @Test
    void notifiesOnlyOnce() {
        api.post("/notifications/scan", "");
        api.post("/notifications/scan", "");
        Api.Response r = api.get("/notifications");
        assertEquals(1, count(r.body(), "\"todoId\"\\s*:\\s*1[^0-9]"), r.body());
    }
}
