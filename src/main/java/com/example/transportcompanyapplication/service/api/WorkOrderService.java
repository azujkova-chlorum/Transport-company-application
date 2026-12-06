package com.example.transportcompanyapplication.service.api;

import com.example.transportcompanyapplication.dto.WorkOrderInfo;
import com.example.transportcompanyapplication.dto.WorkOrderRequest;
import com.example.transportcompanyapplication.model.WorkOrder;

import java.util.List;

public interface WorkOrderService extends CommonService<WorkOrder, Long> {

    List<WorkOrderInfo> getActual();

    WorkOrder create(WorkOrderRequest request);

    WorkOrder changeStatus(Long id, String status);
}
