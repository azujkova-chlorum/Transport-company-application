package com.example.transportcompanyapplication.controller;

import com.example.transportcompanyapplication.dto.InspectionCar;
import com.example.transportcompanyapplication.dto.InspectionReport;
import com.example.transportcompanyapplication.dto.InspectionRequest;
import com.example.transportcompanyapplication.model.CheckItem;
import com.example.transportcompanyapplication.service.api.InspectionService;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.security.Principal;
import java.util.List;

@RestController
@RequestMapping("/api/inspections")
@CrossOrigin(value = "*")
public class InspectionController {
    private final InspectionService service;

    public InspectionController(InspectionService service) {
        this.service = service;
    }

    @GetMapping("/check-items")
    public List<CheckItem> getCheckItems() {
        return service.getCheckItems();
    }

    @GetMapping("/cars")
    public List<InspectionCar> getCars() {
        return service.getCars();
    }

    @PostMapping
    @ResponseStatus(value = HttpStatus.CREATED)
    public InspectionReport inspect(@RequestBody InspectionRequest request, Principal principal) {
        return service.inspect(request, principal.getName());
    }
}
