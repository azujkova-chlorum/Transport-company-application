package com.example.transportcompanyapplication.repository;

import com.example.transportcompanyapplication.model.MedicalCheck;
import com.example.transportcompanyapplication.repository.extended.ExtendedRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.stereotype.Repository;

@Repository
public interface MedicalCheckRepository extends ExtendedRepository<MedicalCheck, Long> {
    @Query(value = "SELECT * FROM medical_checks WHERE driver_id = ?1 " +
            "AND CAST(checked_at AS date) = current_date ORDER BY id DESC LIMIT 1", nativeQuery = true)
    MedicalCheck findTodayByDriver(Long driverId);

    // последнее заключение медосмотра за сутки, если водитель допущен
    @Query(value = "SELECT id FROM last_medical_check(CAST(?1 AS integer)) WHERE admitted", nativeQuery = true)
    Long findTodayAdmittedId(Long driverId);
}
