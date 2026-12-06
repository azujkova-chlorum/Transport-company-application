package com.example.transportcompanyapplication.model;

import javax.persistence.*;
import java.sql.Timestamp;

@Entity
@Table(name = "inspections")
public class Inspection {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "car_id")
    private Long carId;

    @Column(name = "inspector_id")
    private Long inspectorId;

    @Column(name = "kind")
    private String kind;

    @Column(name = "inspected_at", insertable = false, updatable = false)
    private Timestamp inspectedAt;

    @Column(name = "passed")
    private Boolean passed;

    public Inspection() {
    }

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public Long getCarId() {
        return carId;
    }

    public void setCarId(Long carId) {
        this.carId = carId;
    }

    public Long getInspectorId() {
        return inspectorId;
    }

    public void setInspectorId(Long inspectorId) {
        this.inspectorId = inspectorId;
    }

    public String getKind() {
        return kind;
    }

    public void setKind(String kind) {
        this.kind = kind;
    }

    public Timestamp getInspectedAt() {
        return inspectedAt;
    }

    public void setInspectedAt(Timestamp inspectedAt) {
        this.inspectedAt = inspectedAt;
    }

    public Boolean getPassed() {
        return passed;
    }

    public void setPassed(Boolean passed) {
        this.passed = passed;
    }
}
