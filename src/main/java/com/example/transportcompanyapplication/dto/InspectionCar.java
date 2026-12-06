package com.example.transportcompanyapplication.dto;


public class InspectionCar {

    private Long id;
    private String garageNo;
    private String brand;
    private String model;
    private String licensePlate;
    private String status;
    private Boolean todayResult;

    public InspectionCar() {
    }

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public String getGarageNo() {
        return garageNo;
    }

    public void setGarageNo(String garageNo) {
        this.garageNo = garageNo;
    }

    public String getBrand() {
        return brand;
    }

    public void setBrand(String brand) {
        this.brand = brand;
    }

    public String getModel() {
        return model;
    }

    public void setModel(String model) {
        this.model = model;
    }

    public String getLicensePlate() {
        return licensePlate;
    }

    public void setLicensePlate(String licensePlate) {
        this.licensePlate = licensePlate;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public Boolean getTodayResult() {
        return todayResult;
    }

    public void setTodayResult(Boolean todayResult) {
        this.todayResult = todayResult;
    }
}
