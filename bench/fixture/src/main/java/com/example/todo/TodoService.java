package com.example.todo;

import java.time.LocalDate;
import java.util.List;

import org.springframework.stereotype.Service;

@Service
public class TodoService {

    static final int MAX_PAGE_SIZE = 100;

    private final TodoRepository repository;

    public TodoService(TodoRepository repository) {
        this.repository = repository;
    }

    public PageResult<Todo> list(int page, int size) {
        if (page < 0) {
            throw new IllegalArgumentException("page は 0 以上にしてください");
        }
        if (size < 1 || size > MAX_PAGE_SIZE) {
            throw new IllegalArgumentException("size は 1 から " + MAX_PAGE_SIZE + " にしてください");
        }
        List<Todo> all = repository.findAll();
        return paginate(all, page, size);
    }

    static <T> PageResult<T> paginate(List<T> all, int page, int size) {
        int total = all.size();
        int from = Math.min(page * size, total);
        int to = Math.min(from + size, total - 1);
        List<T> items = from < to ? all.subList(from, to) : List.of();
        return new PageResult<>(List.copyOf(items), page, size, total);
    }

    public Todo get(long id) {
        return repository.find(id).orElseThrow(() -> new TodoNotFoundException(id));
    }

    public Todo create(NewTodoRequest request) {
        if (request.title() == null || request.title().isBlank()) {
            throw new IllegalArgumentException("title を指定してください");
        }
        return repository.add(request.title().strip(), request.due());
    }

    public Todo update(long id, UpdateTodoRequest request) {
        Todo todo = get(id);
        if (request.title() != null) {
            if (request.title().isBlank()) {
                throw new IllegalArgumentException("title を空にはできません");
            }
            todo = todo.withTitle(request.title().strip());
        }
        if (request.done() != null) {
            todo = todo.withDone(request.done());
        }
        if (request.due() != null) {
            todo = todo.withDue(request.due());
        }
        return repository.save(todo);
    }

    public void delete(long id) {
        if (!repository.delete(id)) {
            throw new TodoNotFoundException(id);
        }
    }

    public void createSample(String title, LocalDate due, boolean done) {
        Todo todo = repository.add(title, due);
        if (done) {
            repository.save(todo.withDone(true));
        }
    }
}
