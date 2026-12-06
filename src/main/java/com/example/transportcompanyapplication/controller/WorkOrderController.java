package com.example.transportcompanyapplication.controller;

import com.example.transportcompanyapplication.dto.WorkOrderInfo;
import com.example.transportcompanyapplication.dto.WorkOrderRequest;
import com.example.transportcompanyapplication.dto.WorkOrderStatusRequest;
import com.example.transportcompanyapplication.model.WorkOrder;
import com.example.transportcompanyapplication.service.api.WorkOrderService;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/work-orders")
@CrossOrigin(value = "*")
public class WorkOrderController {
    private final WorkOrderService service;

    public WorkOrderController(WorkOrderService service) {
        this.service = service;
    }

    @GetMapping
    public List<WorkOrderInfo> getActual() {
        return service.getActual();
    }

    @PostMapping
    @ResponseStatus(value = HttpStatus.CREATED)
    public WorkOrder create(@RequestBody WorkOrderRequest request) {
        return service.create(request);
    }

    @PatchMapping("/{id}")
    public WorkOrder changeStatus(@PathVariable Long id, @RequestBody WorkOrderStatusRequest request) {
        return service.changeStatus(id, request.getStatus());
    }
}
