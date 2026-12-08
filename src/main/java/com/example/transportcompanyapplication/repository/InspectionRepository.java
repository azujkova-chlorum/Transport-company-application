package com.example.transportcompanyapplication.repository;

import com.example.transportcompanyapplication.model.Inspection;
import com.example.transportcompanyapplication.repository.extended.ExtendedRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface InspectionRepository extends ExtendedRepository<Inspection, Long> {
    @Query(value = "SELECT finalize_inspection(CAST(?1 AS integer))", nativeQuery = true)
    Boolean finalizeInspection(Long inspectionId);

    @Query(value = "SELECT * FROM inspections WHERE car_id = ?1 AND kind = 'PRE' " +
            "AND CAST(inspected_at AS date) = current_date ORDER BY id DESC LIMIT 1", nativeQuery = true)
    Inspection findTodayPreTrip(Long carId);

    // последний завершенный предрейсовый контроль за сутки, если он пройден
    @Query(value = "SELECT id FROM last_pre_inspection(CAST(?1 AS integer)) WHERE passed", nativeQuery = true)
    Long findTodayPassedId(Long carId);

    @Query(value = "SELECT ci.name || coalesce(': ' || r.comment, '') FROM inspection_results r " +
            "JOIN check_items ci ON ci.id = r.check_item_id WHERE r.inspection_id = ?1 AND NOT r.ok ORDER BY ci.id",
            nativeQuery = true)
    List<String> getDefects(Long inspectionId);
}
