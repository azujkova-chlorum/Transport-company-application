package com.example.transportcompanyapplication.repository;

import com.example.transportcompanyapplication.model.InspectionResult;
import com.example.transportcompanyapplication.repository.extended.ExtendedRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface InspectionResultRepository extends ExtendedRepository<InspectionResult, Long> {
}
