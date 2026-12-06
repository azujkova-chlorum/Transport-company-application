package com.example.transportcompanyapplication.repository;

import com.example.transportcompanyapplication.model.Route;
import com.example.transportcompanyapplication.repository.extended.ExtendedRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface RouteRepository extends ExtendedRepository<Route, Long> {
}
