package com.example.transportcompanyapplication.service;

import com.example.transportcompanyapplication.dto.WorkOrderInfo;
import com.example.transportcompanyapplication.dto.WorkOrderRequest;
import com.example.transportcompanyapplication.exceptions.ResourceNotFoundException;
import com.example.transportcompanyapplication.model.Car;
import com.example.transportcompanyapplication.model.WorkOrder;
import com.example.transportcompanyapplication.repository.CarRepository;
import com.example.transportcompanyapplication.repository.WorkOrderRepository;
import com.example.transportcompanyapplication.service.api.WorkOrderService;
import com.example.transportcompanyapplication.util.PatchMapper;
import org.springframework.stereotype.Service;

import java.sql.Timestamp;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.List;

@Service
public class WorkOrderServiceImpl extends CommonServiceImpl<WorkOrder, Long> implements WorkOrderService {
    private final CarRepository carRepository;

    public WorkOrderServiceImpl(WorkOrderRepository repository, PatchMapper<WorkOrder> mapper, CarRepository carRepository) {
        super(repository, mapper);
        this.carRepository = carRepository;
    }

    @Override
    public List<WorkOrderInfo> getActual() {
        SimpleDateFormat format = new SimpleDateFormat("dd.MM.yyyy HH:mm");
        List<WorkOrderInfo> result = new ArrayList<>();
        for (WorkOrder order : ((WorkOrderRepository) repository).findActual()) {
            Car car = carRepository.findById(order.getCarId()).orElseThrow(
                    () -> new ResourceNotFoundException("Car with id = " + order.getCarId() + " not found!")
            );
            WorkOrderInfo info = new WorkOrderInfo();
            info.setId(order.getId());
            info.setSource(order.getSource());
            info.setDescription(order.getDescription());
            info.setStatus(order.getStatus());
            info.setCreated(format.format(order.getCreatedAt()));
            info.setClosed(order.getClosedAt() == null ? null : format.format(order.getClosedAt()));
            info.setGarageNo(car.getGarageNo());
            info.setCar(car.getBrand() + " " + car.getModel());
            info.setLicensePlate(car.getLicensePlate());
            result.add(info);
        }
        return result;
    }

    @Override
    public WorkOrder create(WorkOrderRequest request) {
        carRepository.findById(request.getCarId()).orElseThrow(
                () -> new ResourceNotFoundException("Car with id = " + request.getCarId() + " not found!")
        );
        WorkOrder order = new WorkOrder();
        order.setCarId(request.getCarId());
        order.setSource("DRIVER");
        order.setDescription(request.getDescription());
        order.setStatus("OPEN");
        return save(order);
    }

    @Override
    public WorkOrder changeStatus(Long id, String status) {
        WorkOrder order = findById(id);
        order.setStatus(status);
        order.setClosedAt("CLOSED".equals(status) ? new Timestamp(System.currentTimeMillis()) : null);
        return update(order, id);
    }
}
