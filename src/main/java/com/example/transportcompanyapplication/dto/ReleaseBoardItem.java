package com.example.transportcompanyapplication.dto;

import java.util.List;

public class ReleaseBoardItem {

    private Long id;
    private String garageNo;
    private String brand;
    private String model;
    private String licensePlate;
    private String vehicleClass;
    private String status;
    private Long driverId;
    private String driverName;
    private Double kmBeforeTo1;
    private Double kmBeforeTo2;
    private Double kmBeforeKr;
    private Boolean inspected;
    private Boolean driverAdmitted;
    private Integer openOrders;
    private String waybill;
    private List<String> reasons;

    public ReleaseBoardItem() {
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

    public String getVehicleClass() {
        return vehicleClass;
    }

    public void setVehicleClass(String vehicleClass) {
        this.vehicleClass = vehicleClass;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public Long getDriverId() {
        return driverId;
    }

    public void setDriverId(Long driverId) {
        this.driverId = driverId;
    }

    public String getDriverName() {
        return driverName;
    }

    public void setDriverName(String driverName) {
        this.driverName = driverName;
    }

    public Double getKmBeforeTo1() {
        return kmBeforeTo1;
    }

    public void setKmBeforeTo1(Double kmBeforeTo1) {
        this.kmBeforeTo1 = kmBeforeTo1;
    }

    public Double getKmBeforeTo2() {
        return kmBeforeTo2;
    }

    public void setKmBeforeTo2(Double kmBeforeTo2) {
        this.kmBeforeTo2 = kmBeforeTo2;
    }

    public Double getKmBeforeKr() {
        return kmBeforeKr;
    }

    public void setKmBeforeKr(Double kmBeforeKr) {
        this.kmBeforeKr = kmBeforeKr;
    }

    public Boolean getInspected() {
        return inspected;
    }

    public void setInspected(Boolean inspected) {
        this.inspected = inspected;
    }

    public Boolean getDriverAdmitted() {
        return driverAdmitted;
    }

    public void setDriverAdmitted(Boolean driverAdmitted) {
        this.driverAdmitted = driverAdmitted;
    }

    public Integer getOpenOrders() {
        return openOrders;
    }

    public void setOpenOrders(Integer openOrders) {
        this.openOrders = openOrders;
    }

    public String getWaybill() {
        return waybill;
    }

    public void setWaybill(String waybill) {
        this.waybill = waybill;
    }

    public List<String> getReasons() {
        return reasons;
    }

    public void setReasons(List<String> reasons) {
        this.reasons = reasons;
    }
}
