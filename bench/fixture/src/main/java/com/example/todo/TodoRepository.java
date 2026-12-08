package com.example.todo;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentSkipListMap;
import java.util.concurrent.atomic.AtomicLong;

import org.springframework.stereotype.Repository;

/** メモリ上に TODO を保持する。id の昇順で並ぶ。 */
@Repository
public class TodoRepository {

    private final Map<Long, Todo> todos = new ConcurrentSkipListMap<>();
    private final AtomicLong nextId = new AtomicLong(1);

    public Todo add(String title, LocalDate due) {
        long id = nextId.getAndIncrement();
        Todo todo = new Todo(id, title, false, due);
        todos.put(id, todo);
        return todo;
    }

    public Optional<Todo> find(long id) {
        return Optional.ofNullable(todos.get(id));
    }

    public List<Todo> findAll() {
        return new ArrayList<>(todos.values());
    }

    public Todo save(Todo todo) {
        todos.put(todo.id(), todo);
        return todo;
    }

    public boolean delete(long id) {
        return todos.remove(id) != null;
    }

    public void clear() {
        todos.clear();
        nextId.set(1);
    }
}
