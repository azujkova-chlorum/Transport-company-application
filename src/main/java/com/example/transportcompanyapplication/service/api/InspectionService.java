package com.example.transportcompanyapplication.service.api;

import com.example.transportcompanyapplication.dto.InspectionCar;
import com.example.transportcompanyapplication.dto.InspectionReport;
import com.example.transportcompanyapplication.dto.InspectionRequest;
import com.example.transportcompanyapplication.model.CheckItem;

import java.util.List;

public interface InspectionService {

    List<CheckItem> getCheckItems();

    List<InspectionCar> getCars();

    InspectionReport inspect(InspectionRequest request, String inspectorLogin);
}
