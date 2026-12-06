package com.example.transportcompanyapplication.dto;

import java.util.List;

public class WaybillResponse {

    private Boolean released;
    private String number;
    private List<String> reasons;

    public WaybillResponse() {
    }

    public Boolean getReleased() {
        return released;
    }

    public void setReleased(Boolean released) {
        this.released = released;
    }

    public String getNumber() {
        return number;
    }

    public void setNumber(String number) {
        this.number = number;
    }

    public List<String> getReasons() {
        return reasons;
    }

    public void setReasons(List<String> reasons) {
        this.reasons = reasons;
    }
}
