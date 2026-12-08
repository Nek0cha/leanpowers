package com.example.todo;

public class TodoNotFoundException extends RuntimeException {

    public TodoNotFoundException(long id) {
        super("TODO が見つかりません: " + id);
    }
}
