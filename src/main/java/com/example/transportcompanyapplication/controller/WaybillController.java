package com.example.transportcompanyapplication.controller;

import com.example.transportcompanyapplication.dto.WaybillInfo;
import com.example.transportcompanyapplication.dto.WaybillRequest;
import com.example.transportcompanyapplication.dto.WaybillResponse;
import com.example.transportcompanyapplication.service.api.WaybillService;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/waybills")
@CrossOrigin(value = "*")
public class WaybillController {
    private final WaybillService service;

    public WaybillController(WaybillService service) {
        this.service = service;
    }

    @GetMapping
    public List<WaybillInfo> getActual() {
        return service.getActual();
    }

    @PostMapping
    public ResponseEntity<WaybillResponse> release(@RequestBody WaybillRequest request) {
        WaybillResponse response = service.release(request);
        return new ResponseEntity<>(response, response.getReleased() ? HttpStatus.CREATED : HttpStatus.CONFLICT);
    }

    @PatchMapping("/close/{id}")
    public void close(@PathVariable Long id) {
        service.close(id);
    }
}
