package com.example.transportcompanyapplication.repository;

import com.example.transportcompanyapplication.model.Waybill;
import com.example.transportcompanyapplication.repository.extended.ExtendedRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface WaybillRepository extends ExtendedRepository<Waybill, Long> {
    @Query(value = "SELECT reason FROM check_release(CAST(?1 AS integer), CAST(?2 AS integer))", nativeQuery = true)
    List<String> checkRelease(Long carId, Long driverId);

    @Query(value = "SELECT * FROM waybills WHERE CAST(issued_at AS date) = current_date OR closed_at IS NULL " +
            "ORDER BY id DESC", nativeQuery = true)
    List<Waybill> findActual();

    @Query(value = "SELECT * FROM waybills WHERE car_id = ?1 AND closed_at IS NULL ORDER BY id DESC LIMIT 1",
            nativeQuery = true)
    Waybill findOpenByCar(Long carId);

    @Modifying
    @Query(value = "UPDATE waybills SET closed_at = clock_timestamp() WHERE id = ?1 AND closed_at IS NULL",
            nativeQuery = true)
    int closeOpen(Long id);
}
