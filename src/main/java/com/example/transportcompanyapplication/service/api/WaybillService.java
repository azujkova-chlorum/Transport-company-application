package com.example.transportcompanyapplication.service.api;

import com.example.transportcompanyapplication.dto.WaybillInfo;
import com.example.transportcompanyapplication.dto.WaybillRequest;
import com.example.transportcompanyapplication.dto.WaybillResponse;

import java.util.List;

public interface WaybillService {

    List<WaybillInfo> getActual();

    WaybillResponse release(WaybillRequest request);

    void close(Long id);
}
