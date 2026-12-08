package com.example.todo;

import static org.junit.jupiter.api.Assertions.assertEquals;

import java.util.List;
import java.util.stream.IntStream;

import org.junit.jupiter.api.Test;

class PaginationTest {

    private final List<Integer> ten = IntStream.range(0, 10).boxed().toList();

    @Test
    void firstPage() {
        PageResult<Integer> p = TodoService.paginate(ten, 0, 3);
        assertEquals(List.of(0, 1, 2), p.items());
        assertEquals(10, p.total());
    }

    @Test
    void middlePage() {
        assertEquals(List.of(3, 4, 5), TodoService.paginate(ten, 1, 3).items());
    }

    @Test
    void lastPageContainsRemainingItems() {
        assertEquals(List.of(9), TodoService.paginate(ten, 3, 3).items(),
                "最後のページには残りの要素がすべて入るはず");
    }

    @Test
    void pageBeyondEndIsEmpty() {
        assertEquals(List.of(), TodoService.paginate(ten, 5, 3).items());
    }

    @Test
    void emptyList() {
        PageResult<Integer> p = TodoService.paginate(List.of(), 0, 3);
        assertEquals(List.of(), p.items());
        assertEquals(0, p.total());
    }
}
