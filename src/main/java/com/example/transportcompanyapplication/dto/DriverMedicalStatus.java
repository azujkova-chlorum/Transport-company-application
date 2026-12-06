package com.example.transportcompanyapplication.dto;


public class DriverMedicalStatus {

    private Long id;
    private String name;
    private String license;
    private String licenseValidTo;
    private Boolean licenseExpired;
    private Boolean admitted;
    private String time;

    public DriverMedicalStatus() {
    }

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public String getLicense() {
        return license;
    }

    public void setLicense(String license) {
        this.license = license;
    }

    public String getLicenseValidTo() {
        return licenseValidTo;
    }

    public void setLicenseValidTo(String licenseValidTo) {
        this.licenseValidTo = licenseValidTo;
    }

    public Boolean getLicenseExpired() {
        return licenseExpired;
    }

    public void setLicenseExpired(Boolean licenseExpired) {
        this.licenseExpired = licenseExpired;
    }

    public Boolean getAdmitted() {
        return admitted;
    }

    public void setAdmitted(Boolean admitted) {
        this.admitted = admitted;
    }

    public String getTime() {
        return time;
    }

    public void setTime(String time) {
        this.time = time;
    }
}
