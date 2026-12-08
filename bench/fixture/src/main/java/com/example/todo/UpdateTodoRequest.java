package com.example.todo;

import java.time.LocalDate;

/** 変更する項目だけを指定する。null の項目は変更しない。 */
public record UpdateTodoRequest(String title, Boolean done, LocalDate due) {
}
