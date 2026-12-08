package com.example.todo;

import java.util.List;

/** ページ送りの結果。page は 0 始まり。 */
public record PageResult<T>(List<T> items, int page, int size, int total) {
}
