package com.example.transportcompanyapplication.model;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;

class CarTest {
    @Test
    void newCarStartsWithTheCorrectedIntervals() {
        Car car = new Car();
        car.setNormativeTo1(4000.0);
        car.setNormativeTo2(16000.0);
        car.setNormativeKr(300000.0);
        car.correctKilometrage(0.8, 0.9, 0.8, 0.8);
        car.setDefaultKmBefore();

        assertEquals(2880.0, car.getKmBeforeTo1(), 0.001);
        assertEquals(11520.0, car.getKmBeforeTo2(), 0.001);
        assertEquals(192000.0, car.getKmBeforeKr(), 0.001);
    }

    @Test
    void changingIntervalsPreservesDistanceAndOverdueMileage() {
        Car car = new Car();
        car.setFactTo1(3150.0);
        car.setFactTo2(15000.0);
        car.setFactKr(290000.0);
        car.setKmBeforeTo1(100.0);
        car.setKmBeforeTo2(0.0);
        car.setKmBeforeKr(-20.0);

        car.recalculateKmBefore(2800.0, 16000.0, 280000.0);

        assertEquals(450.0, car.getKmBeforeTo1());
        assertEquals(-1000.0, car.getKmBeforeTo2());
        assertEquals(9980.0, car.getKmBeforeKr());
    }
}
