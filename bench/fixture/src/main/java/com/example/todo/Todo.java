package com.example.todo;

import java.time.LocalDate;

/** TODO 1 件。due は期限 (無い場合は null)。 */
public record Todo(long id, String title, boolean done, LocalDate due) {

    public Todo withTitle(String newTitle) {
        return new Todo(id, newTitle, done, due);
    }

    public Todo withDone(boolean newDone) {
        return new Todo(id, title, newDone, due);
    }

    public Todo withDue(LocalDate newDue) {
        return new Todo(id, title, done, newDue);
    }
}
