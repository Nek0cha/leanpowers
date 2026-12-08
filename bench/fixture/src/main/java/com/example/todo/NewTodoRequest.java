package com.example.todo;

import java.time.LocalDate;

public record NewTodoRequest(String title, LocalDate due) {
}
