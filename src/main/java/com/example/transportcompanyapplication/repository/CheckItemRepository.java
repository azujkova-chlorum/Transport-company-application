package com.example.transportcompanyapplication.repository;

import com.example.transportcompanyapplication.model.CheckItem;
import com.example.transportcompanyapplication.repository.extended.ExtendedRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface CheckItemRepository extends ExtendedRepository<CheckItem, Long> {
}
