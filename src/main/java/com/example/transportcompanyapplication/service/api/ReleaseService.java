package com.example.transportcompanyapplication.service.api;

import com.example.transportcompanyapplication.dto.ReleaseBoardItem;
import com.example.transportcompanyapplication.model.Route;

import java.util.List;

public interface ReleaseService {

    List<ReleaseBoardItem> getBoard();

    List<String> checkRelease(Long carId, Long driverId);

    List<Route> getRoutes();
}
