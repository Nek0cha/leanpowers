package com.example.todo;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.time.LocalDate;

import org.junit.jupiter.api.Test;

class TodoServiceTest {

    private final TodoService service = new TodoService(new TodoRepository());

    @Test
    void createTrimsTitle() {
        Todo t = service.create(new NewTodoRequest("  買い物  ", null));
        assertEquals("買い物", t.title());
    }

    @Test
    void createRejectsBlankTitle() {
        assertThrows(IllegalArgumentException.class, () -> service.create(new NewTodoRequest(" ", null)));
    }

    @Test
    void updateOnlyGivenFields() {
        Todo t = service.create(new NewTodoRequest("a", LocalDate.of(2030, 1, 1)));
        Todo u = service.update(t.id(), new UpdateTodoRequest(null, true, null));
        assertTrue(u.done());
        assertEquals("a", u.title());
        assertEquals(LocalDate.of(2030, 1, 1), u.due());
    }

    @Test
    void deleteMissingThrows() {
        assertThrows(TodoNotFoundException.class, () -> service.delete(99));
    }

    @Test
    void listRejectsBadSize() {
        assertThrows(IllegalArgumentException.class, () -> service.list(0, 0));
        assertThrows(IllegalArgumentException.class, () -> service.list(0, 101));
    }
}
