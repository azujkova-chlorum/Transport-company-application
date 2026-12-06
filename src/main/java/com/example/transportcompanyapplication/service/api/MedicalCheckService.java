package com.example.transportcompanyapplication.service.api;

import com.example.transportcompanyapplication.dto.DriverMedicalStatus;
import com.example.transportcompanyapplication.dto.MedicalCheckRequest;
import com.example.transportcompanyapplication.model.MedicalCheck;

import java.util.List;

public interface MedicalCheckService {

    List<DriverMedicalStatus> getDriversStatus();

    MedicalCheck save(MedicalCheckRequest request, String medicLogin);
}
