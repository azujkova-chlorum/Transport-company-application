package com.example.transportcompanyapplication.repository;

import com.example.transportcompanyapplication.model.Car;
import com.example.transportcompanyapplication.repository.extended.ExtendedRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface CarRepository extends ExtendedRepository<Car, Long> {
    @Query(value = "SELECT id FROM cars WHERE id = ?1 FOR UPDATE", nativeQuery = true)
    Long lockById(Long id);

    @Query("SELECT car.id FROM Car car ORDER BY car.id")
    List<Long> findAllIds();

    @Query(value = "SELECT perform_maintenance(CAST(?1 AS integer), ?2)", nativeQuery = true)
    boolean performMaintenance(Long carId, String type);
}
