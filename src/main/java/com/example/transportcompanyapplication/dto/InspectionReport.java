package com.example.transportcompanyapplication.dto;

import java.util.List;

public class InspectionReport {

    private Long id;
    private Boolean passed;
    private List<String> defects;

    public InspectionReport() {
    }

    public Long getId() {
        return id;
    }

    public void setId(Long id) {
        this.id = id;
    }

    public Boolean getPassed() {
        return passed;
    }

    public void setPassed(Boolean passed) {
        this.passed = passed;
    }

    public List<String> getDefects() {
        return defects;
    }

    public void setDefects(List<String> defects) {
        this.defects = defects;
    }
}
