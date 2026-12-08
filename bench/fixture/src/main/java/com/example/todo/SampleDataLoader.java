package com.example.todo;

import java.time.LocalDate;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.stereotype.Component;

/**
 * 起動時にサンプルデータを読み込む。
 * 外部の初期データを読み込む想定で、読み込みには少し時間がかかる。
 */
@Component
public class SampleDataLoader implements ApplicationRunner {

    private final TodoService service;
    private final boolean seed;

    public SampleDataLoader(TodoService service, @Value("${todo.seed:true}") boolean seed) {
        this.service = service;
        this.seed = seed;
    }

    @Override
    public void run(ApplicationArguments args) throws InterruptedException {
        // 初期データの取得にかかる時間を模している
        Thread.sleep(1500);
        if (!seed) {
            return;
        }
        LocalDate today = LocalDate.now();
        service.createSample("牛乳を買う", today.plusDays(1), false);
        service.createSample("請求書を払う", today.minusDays(2), false);
        service.createSample("歯医者を予約する", today.minusDays(5), true);
        service.createSample("週報を書く", today.plusDays(3), false);
        service.createSample("部屋を掃除する", null, false);
    }
}
