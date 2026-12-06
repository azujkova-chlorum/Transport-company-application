package com.example.transportcompanyapplication.controller;

import com.example.transportcompanyapplication.dto.DriverMedicalStatus;
import com.example.transportcompanyapplication.dto.MedicalCheckRequest;
import com.example.transportcompanyapplication.model.MedicalCheck;
import com.example.transportcompanyapplication.service.api.MedicalCheckService;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.security.Principal;
import java.util.List;

@RestController
@RequestMapping("/api/medical-checks")
@CrossOrigin(value = "*")
public class MedicalCheckController {
    private final MedicalCheckService service;

    public MedicalCheckController(MedicalCheckService service) {
        this.service = service;
    }

    @GetMapping
    public List<DriverMedicalStatus> getDriversStatus() {
        return service.getDriversStatus();
    }

    @PostMapping
    @ResponseStatus(value = HttpStatus.CREATED)
    public MedicalCheck save(@RequestBody MedicalCheckRequest request, Principal principal) {
        return service.save(request, principal.getName());
    }
}
