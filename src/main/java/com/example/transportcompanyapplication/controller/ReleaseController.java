package com.example.transportcompanyapplication.controller;

import com.example.transportcompanyapplication.dto.ReleaseBoardItem;
import com.example.transportcompanyapplication.model.Route;
import com.example.transportcompanyapplication.service.api.ReleaseService;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/release")
@CrossOrigin(value = "*")
public class ReleaseController {
    private final ReleaseService service;

    public ReleaseController(ReleaseService service) {
        this.service = service;
    }

    @GetMapping("/board")
    public List<ReleaseBoardItem> getBoard() {
        return service.getBoard();
    }

    @GetMapping("/check")
    public List<String> checkRelease(@RequestParam Long carId, @RequestParam Long driverId) {
        return service.checkRelease(carId, driverId);
    }

    @GetMapping("/routes")
    public List<Route> getRoutes() {
        return service.getRoutes();
    }
}
