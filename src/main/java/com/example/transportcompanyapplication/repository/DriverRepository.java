package com.example.transportcompanyapplication.repository;

import com.example.transportcompanyapplication.model.Driver;
import com.example.transportcompanyapplication.repository.extended.ExtendedRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface DriverRepository extends ExtendedRepository<Driver, Long> {
    @Query(value = "SELECT d.* FROM drivers d " +
            "WHERE NOT EXISTS (SELECT 1 FROM cars c WHERE c.driver_id = d.id) ORDER BY d.id",
            nativeQuery = true)
    List<Driver> getFreeDrivers();
}
