package com.example.transportcompanyapplication.dto;

import java.util.List;

public class InspectionRequest {

    private Long carId;
    private String kind;
    private List<InspectionItem> results;

    public InspectionRequest() {
    }

    public Long getCarId() {
        return carId;
    }

    public void setCarId(Long carId) {
        this.carId = carId;
    }

    public String getKind() {
        return kind;
    }

    public void setKind(String kind) {
        this.kind = kind;
    }

    public List<InspectionItem> getResults() {
        return results;
    }

    public void setResults(List<InspectionItem> results) {
        this.results = results;
    }
}
