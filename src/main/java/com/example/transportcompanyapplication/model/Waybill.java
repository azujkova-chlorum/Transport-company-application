package com.example.transportcompanyapplication.model;

import org.hibernate.annotations.Generated;
import org.hibernate.annotations.GenerationTime;

import javax.persistence.*;
import java.sql.Timestamp;

@Entity
@Table(name = "waybills")
public class Waybill {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Generated(GenerationTime.INSERT)
    @Column(name = "number", insertable = false, updatable = false)
    private String number;

    @Column(name = "car_id")
    private Long carId;

    @Column(name = "driver_id")
    private Long driverId;

    @Column(name = "route_id")
    private Long routeId;

    @Column(name = "inspection_id")
    private Long inspectionId;

    @Column(name = "medical_check_id")
    private Long medicalCheckId;

    @Column(name = "issued_at", insertable = false, updatable = false)
    private Timestamp issuedAt;

    @Column(name = "kilometrage_out", insertable = false, updatable = false)
    private Double kilometrageOut;

    @Column(name = "kilometrage_in", insertable = false, updatable = false)
    private Double kilometrageIn;

    @Column(name = "closed_at")
    private Timestamp closedAt;

    public Waybill() {
    }

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public String getNumber() {
        return number;
    }

    public void setNumber(String number) {
        this.number = number;
    }

    public Long getCarId() {
        return carId;
    }

    public void setCarId(Long carId) {
        this.carId = carId;
    }

    public Long getDriverId() {
        return driverId;
    }

    public void setDriverId(Long driverId) {
        this.driverId = driverId;
    }

    public Long getRouteId() {
        return routeId;
    }

    public void setRouteId(Long routeId) {
        this.routeId = routeId;
    }

    public Long getInspectionId() {
        return inspectionId;
    }

    public void setInspectionId(Long inspectionId) {
        this.inspectionId = inspectionId;
    }

    public Long getMedicalCheckId() {
        return medicalCheckId;
    }

    public void setMedicalCheckId(Long medicalCheckId) {
        this.medicalCheckId = medicalCheckId;
    }

    public Timestamp getIssuedAt() {
        return issuedAt;
    }

    public void setIssuedAt(Timestamp issuedAt) {
        this.issuedAt = issuedAt;
    }

    public Double getKilometrageOut() {
        return kilometrageOut;
    }

    public void setKilometrageOut(Double kilometrageOut) {
        this.kilometrageOut = kilometrageOut;
    }

    public Double getKilometrageIn() {
        return kilometrageIn;
    }

    public void setKilometrageIn(Double kilometrageIn) {
        this.kilometrageIn = kilometrageIn;
    }

    public Timestamp getClosedAt() {
        return closedAt;
    }

    public void setClosedAt(Timestamp closedAt) {
        this.closedAt = closedAt;
    }
}
