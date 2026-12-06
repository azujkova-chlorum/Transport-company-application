package com.example.transportcompanyapplication.dto;


public class MedicalCheckRequest {

    private Long driverId;
    private Boolean admitted;

    public MedicalCheckRequest() {
    }

    public Long getDriverId() {
        return driverId;
    }

    public void setDriverId(Long driverId) {
        this.driverId = driverId;
    }

    public Boolean getAdmitted() {
        return admitted;
    }

    public void setAdmitted(Boolean admitted) {
        this.admitted = admitted;
    }
}
