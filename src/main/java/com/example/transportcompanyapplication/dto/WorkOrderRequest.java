package com.example.transportcompanyapplication.dto;


public class WorkOrderRequest {

    private Long carId;
    private String description;

    public WorkOrderRequest() {
    }

    public Long getCarId() {
        return carId;
    }

    public void setCarId(Long carId) {
        this.carId = carId;
    }

    public String getDescription() {
        return description;
    }

    public void setDescription(String description) {
        this.description = description;
    }
}
